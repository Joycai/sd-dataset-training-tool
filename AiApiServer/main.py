import io
import logging
import pathlib
import traceback

from flask import Flask, request
from flask_restful import Resource, Api
from PIL import Image

from modules import cmd_args, settings

# Load persisted settings before importing models: importing models triggers
# paths.initialize(), which reads settings.current.interrogator_model_dir.
settings.load()

import models
from modules import utilities
from modules.image_processing import process_foreground
from modules.model_parameters import (
    create_dict_from_additional_parameters, editors_params, extract_tag_ret,
    get_model_base_info_list, taggers_params, translators_params,
)
from modules.model_runtime import ModelRuntime
from modules.server_dataclasses import (
    ConfigResponse, EditImageRequest, EditImageResponse, InterrogateImageRequest,
    InterrogateImageResponse, InterrogateImageResult, ObjectDataType, TagEntry,
    TranslateRequest, TranslateTextResponse,
)
from modules.translators.seed_x_translator import LANGUAGES

# All routes, including foreground processing, use a single shared device.
_runtime = ModelRuntime(models)
interrogate_image = _runtime.interrogate_image
edit_image = _runtime.edit_image
translate_text = _runtime.translate_text
_unload_all_models_locked = _runtime.unload_all

ALLOW_VIDEO_DIR = None

app = Flask(__name__)
app.config['MAX_CONTENT_LENGTH'] = 128 * 1024 * 1024
api = Api(app)
app.logger.setLevel(logging.ERROR)


def _validate_video_path(raw_bytes: bytes) -> str:
    if not ALLOW_VIDEO_DIR:
        raise ValueError("VIDEO_PATH requests are disabled; start the server with --allow-video-dir.")
    allowed_dir = pathlib.Path(ALLOW_VIDEO_DIR).resolve()
    raw_path = raw_bytes.decode("utf-8")
    resolved = pathlib.Path(raw_path).resolve()
    if not resolved.is_relative_to(allowed_dir) or not resolved.is_file():
        raise ValueError("VIDEO_PATH must refer to an existing file inside --allow-video-dir.")
    return str(resolved)


def _is_oom_error(exc: Exception) -> bool:
    return "out of memory" in str(exc).lower()


# Get all model list
class GetConfig(Resource):
    def get(self):
        result = ConfigResponse()
        result.Interrogators = get_model_base_info_list(models.INTERROGATOR_MAP)
        result.Editors = get_model_base_info_list(models.EDITOR_MAP)
        result.Translators = get_model_base_info_list(models.TRANSLATOR_MAP)
        return result.to_dict(), 200


# Get model list by type
class ListModelsByType(Resource):
    def get(self):
        result = ConfigResponse()
        model_type = request.args.get("name")

        result.Interrogators = get_model_base_info_list(models.INTERROGATOR_MAP, model_type)
        result.Editors = get_model_base_info_list(models.EDITOR_MAP, model_type)
        result.Translators = get_model_base_info_list(models.TRANSLATOR_MAP, model_type)
        return result.to_dict(), 200


class GetModelParams(Resource):
    def post(self):
        data = request.get_json(silent=True)
        if not isinstance(data, dict) or not isinstance(data.get("Name"), str):
            return {"error": "Invalid JSON body"}, 400
        model_name = data["Name"]
        tg_params = taggers_params(model_name)
        ed_params = editors_params(model_name)
        tr_params = translators_params(model_name)
        if tg_params.Success:
            return tg_params.to_dict(), 200
        elif ed_params.Success:
            return ed_params.to_dict(), 200
        elif tr_params.Success:
            return tr_params.to_dict(), 200
        else:
            return tg_params.to_dict(), 200


class SetCustomSystemPrompt(Resource):
    def post(self):
        data = request.get_json(silent=True)
        if not isinstance(data, dict) or not isinstance(data.get("Prompt"), str):
            return {"error": "Invalid JSON body"}, 400
        prompt = data["Prompt"]
        settings.current = settings.current._replace(custom_system_prompt=prompt)
        return {}, 200


class InterrogateImage(Resource):
    def post(self):
        data = request.get_json(silent=True)
        if not isinstance(data, dict):
            return {"error": "Invalid JSON body"}, 400
        try:
            int_request = InterrogateImageRequest.from_dict(data)
        except (KeyError, TypeError, ValueError) as exc:
            return {"error": f"Invalid request: {exc}"}, 400
        return self.interrogate_image(int_request).to_dict(), 200

    def interrogate_image(self, int_request: InterrogateImageRequest):
        ret = InterrogateImageResponse()
        print("Interrogate Request!")
        print("File name: ", int_request.FileName)
        if int_request.DataType == ObjectDataType.IMAGE_BYTE_ARRAY:
            print("File size: ", len(int_request.DataObject))
        print("File type: ", int_request.DataType.name)
        for network_conf in int_request.Models:
            if network_conf.ModelName not in models.INTERROGATOR_MAP:
                ret.Success = False
                ret.ErrorMessage = "Image Interrogator named '%s' is not a valid interrogator name. Known interrogators: '%s'" % (
                    network_conf.ModelName, list(models.INTERROGATOR_MAP.keys())
                )
                print(ret.ErrorMessage)
                return ret

        if not int_request.DataObject:
            ret.Success = False
            ret.ErrorMessage = "Interrogate Failed - Received no image!"
            print(ret.ErrorMessage)
            return ret

        data_object = int_request.DataObject
        if int_request.DataType == ObjectDataType.VIDEO_PATH:
            try:
                validated_path = _validate_video_path(int_request.DataObject)
                data_object = validated_path.encode("utf-8")
            except (UnicodeDecodeError, ValueError, OSError) as exc:
                ret.Success = False
                ret.ErrorMessage = str(exc)
                return ret

        serialize_vram = bool(int_request.SerializeVramUsage)

        for attempt in range(2):
            results = []
            try:
                for network_conf in int_request.Models:
                    param_dict = create_dict_from_additional_parameters(network_conf.AdditionalParameters)
                    model_inst = models.INTERROGATOR_MAP[network_conf.ModelName]
                    threshold = param_dict.get('threshold', getattr(model_inst, 'threshold', 1.0))
                    tag_ret = interrogate_image(
                        network_conf.ModelName,
                        data_object,
                        int_request.DataType,
                        param_dict,
                        skip_online=int_request.SkipInternetRequests,
                        serialize_vram=serialize_vram,
                    )
                    network_tags = extract_tag_ret(tag_ret, threshold)

                    net_resp = InterrogateImageResult()
                    net_resp.ModelName = network_conf.ModelName
                    # Distinguish valid below-threshold scores from an empty
                    # legacy response caused by a partially loaded model.
                    net_resp.FilteredByThreshold = isinstance(tag_ret, dict) and not network_tags

                    for tag, probability in network_tags.items():
                        tag_obj = TagEntry(
                            Tag=tag,
                            Probability=probability,
                        )
                        net_resp.Tags.append(tag_obj)

                    results.append(net_resp)

                ret.Result = results
                ret.Success = True
                ret.ErrorMessage = "Image successfully processed."
                print(ret.ErrorMessage)
                return ret

            except Exception as e:
                if attempt == 0 and _is_oom_error(e) and not serialize_vram:
                    print("Ran out of VRAM while trying to perform image interrogation. Retrying without")
                    print("keeping all interrogator networks in VRAM simultaneously.")
                    _unload_all_models_locked()
                    serialize_vram = True
                    continue

                ret.Success = False
                ret.ErrorMessage = str(e)
                print("Exception processing item!")
                print("Exception string: '%s'" % (str(e),))
                traceback.print_exc()
                return ret

        return ret


class EditImage(Resource):
    def post(self):
        data = request.get_json(silent=True)
        if not isinstance(data, dict):
            return {"error": "Invalid JSON body"}, 400
        try:
            ed_request = EditImageRequest.from_dict(data)
        except (KeyError, TypeError, ValueError) as exc:
            return {"error": f"Invalid request: {exc}"}, 400
        return self.edit_image(ed_request).to_dict(), 200

    def edit_image(self, int_request: EditImageRequest):
        ret = EditImageResponse()
        print("Editor Request!")
        print("File name: ", int_request.FileName)
        print("File size: ", len(int_request.Image))
        if int_request.Model.ModelName not in models.EDITOR_MAP:
            ret.Success = False
            ret.ErrorMessage = "Image Editor named '%s' is not a valid editor name. Known editors: '%s'" % (
                int_request.Model.ModelName, list(models.EDITOR_MAP.keys())
            )
            print(ret.ErrorMessage)
            return ret

        if not int_request.Image:
            ret.Success = False
            ret.ErrorMessage = "Interrogate Failed - Received no image!"
            print(ret.ErrorMessage)
            return ret

        serialize_vram = bool(int_request.SerializeVramUsage)

        for attempt in range(2):
            img_ret = None
            converted = None
            try:
                image_bytes = int_request.Image
                param_dict = create_dict_from_additional_parameters(int_request.Model.AdditionalParameters)
                with Image.open(io.BytesIO(image_bytes)) as image_obj:
                    img_ret = edit_image(
                        int_request.Model.ModelName,
                        image_obj,
                        param_dict,
                        skip_online=int_request.SkipInternetRequests,
                        serialize_vram=serialize_vram,
                    )
                    format = img_ret.format
                    mode = img_ret.mode
                    if format is None:
                        file_extension = pathlib.Path(int_request.FileName).suffix.lower()
                        if file_extension == '.png':
                            format = 'PNG'
                        elif file_extension in ('.jpg', '.jpeg'):
                            format = 'JPEG'
                        elif file_extension == '.bmp':
                            format = 'BMP'
                        elif file_extension == '.webp':
                            format = 'WEBP'
                        else:
                            format = file_extension[1:].upper()
                    # Removing alpha channel for bmp and jpg formats
                    if format in ('JPEG', 'BMP') and mode == 'RGBA':
                        converted = utilities.remove_transparency(img_ret).convert("RGB")
                        out_img = converted
                    else:
                        out_img = img_ret
                    img_byte_arr = io.BytesIO()
                    out_img.save(img_byte_arr, format=format)
                    ret.Image = img_byte_arr.getvalue()
                    if img_ret is image_obj:
                        img_ret = None
                ret.Success = True
                ret.ErrorMessage = "Image successfully processed."
                print(ret.ErrorMessage)
                return ret

            except Exception as e:
                if attempt == 0 and _is_oom_error(e) and not serialize_vram:
                    print("Ran out of VRAM while trying to perform image edit. Retrying without")
                    print("keeping all networks in VRAM simultaneously.")
                    _unload_all_models_locked()
                    serialize_vram = True
                    continue

                ret.Success = False
                ret.ErrorMessage = str(e)
                print("Exception processing item!")
                print("Exception string: '%s'" % (str(e),))
                traceback.print_exc()
                return ret
            finally:
                if converted is not None:
                    try:
                        converted.close()
                    except Exception:
                        pass
                if img_ret is not None:
                    try:
                        img_ret.close()
                    except Exception:
                        pass

        return ret


class TranslateText(Resource):
    def post(self):
        data = request.get_json(silent=True)
        if not isinstance(data, dict):
            return {"error": "Invalid JSON body"}, 400
        try:
            tr_request = TranslateRequest.from_dict(data)
        except (KeyError, TypeError, ValueError) as exc:
            return {"error": f"Invalid request: {exc}"}, 400
        return self.translate_text(tr_request).to_dict(), 200

    def translate_text(self, tr_request: TranslateRequest):
        ret = TranslateTextResponse()
        print("Translate Request!")
        print("Original text: ", tr_request.Text)
        print("From lang: ", tr_request.FromLang)
        print("To lang: ", tr_request.ToLang)
        if tr_request.Model.ModelName not in models.TRANSLATOR_MAP:
            ret.Success = False
            ret.ErrorMessage = "Translator named '%s' is not a valid translator name. Known translators: '%s'" % (
                tr_request.Model.ModelName, list(models.TRANSLATOR_MAP.keys())
            )
            print(ret.ErrorMessage)
            return ret

        if tr_request.FromLang not in LANGUAGES.keys() or tr_request.ToLang not in LANGUAGES.keys():
            ret.Success = False
            ret.ErrorMessage = "Unsupported language"
            print(ret.ErrorMessage)
            return ret

        serialize_vram = bool(tr_request.SerializeVramUsage)

        for attempt in range(2):
            try:
                param_dict = create_dict_from_additional_parameters(tr_request.Model.AdditionalParameters)
                translated_text = translate_text(
                    tr_request.Model.ModelName,
                    tr_request.Text,
                    tr_request.FromLang,
                    tr_request.ToLang,
                    param_dict,
                    skip_online=tr_request.SkipInternetRequests,
                    serialize_vram=serialize_vram,
                )
                ret.TranslatedText = translated_text
                ret.Success = True
                ret.ErrorMessage = "Text successfully translated."
                print(ret.ErrorMessage)
                print(ret.TranslatedText)
                return ret

            except Exception as e:
                if attempt == 0 and _is_oom_error(e) and not serialize_vram:
                    print("Ran out of VRAM while trying to perform translation. Retrying without")
                    print("keeping all networks in VRAM simultaneously.")
                    _unload_all_models_locked()
                    serialize_vram = True
                    continue

                ret.Success = False
                ret.ErrorMessage = str(e)
                print("Exception processing item!")
                print("Exception string: '%s'" % (str(e),))
                traceback.print_exc()
                return ret

        return ret


class ImageProcessingCapabilities(Resource):
    def get(self):
        return {"version": 1, "foreground_models": list(models.EDITOR_MAP),
                "output_formats": ["png"], "coordinate_frame": "exif_normalized_pixels",
                "named_object_detection": False}, 200


class ProcessForeground(Resource):
    def post(self):
        data = request.get_json(silent=True)
        if not isinstance(data, dict) or data.get("model") not in models.EDITOR_MAP:
            return {"error": "Choose an available foreground model"}, 400
        try:
            return process_foreground(data, lambda name, image: edit_image(name, image, {}, False)), 200
        except (ValueError, TypeError, OSError) as exc:
            return {"error": str(exc)}, 400
        except Exception as exc:
            return {"error": str(exc)}, 500


api.add_resource(ImageProcessingCapabilities, '/v1/imageprocessing/capabilities')
api.add_resource(ProcessForeground, '/v1/imageprocessing/foreground')
api.add_resource(GetConfig, '/getconfig')
api.add_resource(ListModelsByType, '/listmodelsbytype')
api.add_resource(GetModelParams, '/getmodelparams')
api.add_resource(InterrogateImage, '/interrogateimage')
api.add_resource(EditImage, '/editimage')
api.add_resource(TranslateText, '/translate')
api.add_resource(SetCustomSystemPrompt, '/setcustomsystemprompt', '/setcustomsustemprompt')

if __name__ == '__main__':
    opts = cmd_args.get_args()
    ALLOW_VIDEO_DIR = opts.allow_video_dir
    models.init()
    app.run(debug=False, host=opts.host, port=opts.port)
