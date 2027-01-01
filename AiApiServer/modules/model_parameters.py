"""Convert wire parameters and model catalog entries without invoking inference."""

import math

import models
from modules.server_dataclasses import ModelAdditionalParameters, ModelBaseInfo, ModelParamResponse
from modules.translators.seed_x_translator import LANGUAGES


def extract_tag_ret(tags_in, threshold):
    ret = {}

    if isinstance(tags_in, dict):
        if not tags_in or not math.isfinite(threshold):
            raise ValueError("Expected tag scores and a finite threshold.")
        for tag, probability in tags_in.items():
            # The client may apply a higher threshold after collecting evidence.
            score = float(probability)
            if not math.isfinite(score):
                raise ValueError("Invalid tag prediction score.")
            if score >= threshold:
                ret[tag] = score

    elif isinstance(tags_in, (list, tuple)):
        for tag in tags_in:
            ret[tag] = 1

    else:
        raise RuntimeError("Tags must either be a list or a dict")

    return ret


def create_interrogator_parameter(key, value, type, comment):
    return ModelAdditionalParameters(Key=key, Value=value, Type=type, Comment=comment)


def create_dict_from_additional_parameters(param_list):
    result = {}
    for param in param_list:
        if param.Type == "float1":
            result[param.Key] = float(param.Value)
        elif param.Type == "int":
            result[param.Key] = int(param.Value)
        elif param.Type in ("string", "list"):
            result[param.Key] = param.Value
        elif param.Type == "bool":
            result[param.Key] = param.Value.lower()
    return result


def get_model_base_info_list(model_map: dict, type_name: str = None):
    result = []
    for key, value in model_map.items():
        if type_name is None or value.type == type_name:
            mbi = ModelBaseInfo()
            mbi.ModelName = key
            mbi.SupportedVideo = value.video_supported
            if value.repo_name != "":
                mbi.RepositoryLink = "https://huggingface.co/" + value.repo_name
            meta = models.MODEL_METADATA.get(key, {})
            mbi.Category = models.MODEL_CATEGORIES.get(value.type, "caption")
            mbi.Recommended = meta.get("recommended", False)
            mbi.Uncensored = meta.get("uncensored", False)
            mbi.Legacy = meta.get("legacy", False)
            mbi.VramGB = float(meta.get("vram_gb", 0))
            mbi.Description = meta.get("description", "")
            mbi.Advice = meta.get("advice", "")
            result.append(mbi)
    return result


def taggers_params(model_name):
    result = ModelParamResponse()
    if model_name not in models.INTERROGATOR_MAP:
        result.ErrorMessage = "model not found!"
        return result
    result.Success = True
    int_instance = models.INTERROGATOR_MAP[model_name]
    if int_instance.type == "wd":
        result.Type = "wd"
        result.Parameters.append(
            create_interrogator_parameter("threshold", str(int_instance.threshold), "float1", ""))
    elif int_instance.type == "florence2":
        result.Type = "florence2"
        result.Parameters.append(
            create_interrogator_parameter("cmd", (",").join(int_instance.commands), "list", ""))
        result.Parameters.append(create_interrogator_parameter("prompt", int_instance.defaultPrompt, "string", ""))
        result.Parameters.append(
            create_interrogator_parameter("split", "false", "bool", "Split lines with commas"))
        result.Parameters.append(create_interrogator_parameter("Comment",
                                                               "The \"prompt\" field is only used with the "
                                                               "<CAPTION_TO_PHRASE_GROUNDING> command.",
                                                               "label", ""))
    elif int_instance.type == "moondream2":
        result.Type = "moondream2"
        result.Parameters.append(
            create_interrogator_parameter("cmd", (",").join(int_instance.commands), "list", ""))
        result.Parameters.append(create_interrogator_parameter("query", int_instance.defaultPrompt, "string", ""))
        result.Parameters.append(
            create_interrogator_parameter("split", "false", "bool", "Split lines with commas"))
        result.Parameters.append(create_interrogator_parameter("Comment",
                                                               "Only \"Short_caption\", \"Normal_caption\", \"Visual_query\"\n"
                                                               "are used to create captions.\nThe \"query\" field is "
                                                               "only used with \"Visual_query\".",
                                                               "label", ""))
    elif int_instance.type == "joycaption":
        result.Type = "joycaption"
        result.Parameters.append(create_interrogator_parameter("query", int_instance.defaultPrompt, "string", ""))
        result.Parameters.append(
            create_interrogator_parameter("split", "false", "bool", "Split lines with commas"))
        result.Parameters.append(create_interrogator_parameter("Comment",
                                                               "You can see examples of requests on the project page "
                                                               "https://github.com/fpgaminer/joycaption",
                                                               "label", ""))
    elif int_instance.type in ("qwen25", "keye"):
        result.Type = int_instance.type
        result.Parameters.append(create_interrogator_parameter("query", int_instance.defaultPrompt, "string", ""))
        result.Parameters.append(
            create_interrogator_parameter("fps", int_instance.fps, "int", "Fps limit for video reading"))
        result.Parameters.append(create_interrogator_parameter("max_frames", int_instance.max_frames, "int",
                                                               "Maximum number of frames to analyze. -1 for default value."))
        result.Parameters.append(create_interrogator_parameter("min_pixels", int_instance.min_pixels, "int",
                                                               "Image Resolution for performance boost. -1 for default value. For example 256 * 28 * 28 = 200704."))
        result.Parameters.append(create_interrogator_parameter("max_pixels", int_instance.max_pixels, "int",
                                                               "Image Resolution for performance boost. -1 for default value. For example 1280 * 28 * 28 = 1003520."))
        result.Parameters.append(
            create_interrogator_parameter("split", "false", "bool", "Split lines with commas"))
    elif int_instance.type == "blip":
        result.Type = "blip"
    elif int_instance.type == "blip2":
        result.Type = "blip2"
    elif int_instance.type == "gitlarge":
        result.Type = "gitlarge"
    elif int_instance.type == "dd":
        result.Type = "dd"
        result.Parameters.append(
            create_interrogator_parameter("threshold", str(int_instance.threshold), "float1", ""))
    return result


def editors_params(model_name):
    result = ModelParamResponse()
    if model_name not in models.EDITOR_MAP:
        result.ErrorMessage = "model not found!"
        return result
    result.Success = True
    int_instance = models.EDITOR_MAP[model_name]
    if int_instance.type == "rmbg2":
        result.Type = "rmbg2"
    return result


def translators_params(model_name):
    result = ModelParamResponse()
    if model_name not in models.TRANSLATOR_MAP:
        result.ErrorMessage = "model not found!"
        return result
    result.Success = True
    int_instance = models.TRANSLATOR_MAP[model_name]
    if int_instance.type == "seedx":
        result.Type = "seedx"
        result.Parameters.append(
            create_interrogator_parameter("languages", (",").join(LANGUAGES.keys()), "list", ""))
    return result
