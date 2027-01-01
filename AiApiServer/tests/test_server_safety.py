import importlib
import io
import logging
import sys
import tempfile
import types
import unittest
from concurrent.futures import ThreadPoolExecutor
from threading import Event
from pathlib import Path
from unittest import mock

from PIL import Image

SERVER_DIR = Path(__file__).resolve().parents[1]
if str(SERVER_DIR) not in sys.path:
    sys.path.insert(0, str(SERVER_DIR))


class _FakeFlask:
    def __init__(self, _name):
        self.config = {}
        self.logger = logging.getLogger("test_server_safety")


class _FakeApi:
    def __init__(self, _app):
        pass

    def add_resource(self, *_args, **_kwargs):
        pass


class _FakeRequest:
    def __init__(self):
        self._json = None

    def get_json(self, silent=False):
        if self._json is None and not silent:
            raise ValueError("Invalid JSON")
        return self._json


def _load_main():
    fake_flask = types.ModuleType("flask")
    fake_flask.Flask = _FakeFlask
    fake_request = _FakeRequest()
    fake_flask.request = fake_request

    fake_flask_restful = types.ModuleType("flask_restful")
    fake_flask_restful.Resource = object
    fake_flask_restful.Api = _FakeApi

    fake_tqdm = types.ModuleType("tqdm")
    fake_tqdm.tqdm = lambda x, **_kw: x

    fake_dcj = types.ModuleType("dataclasses_json")
    fake_dcj.dataclass_json = lambda cls: cls
    fake_dcj.config = lambda **_kw: {}

    fake_models = types.ModuleType("models")
    fake_models.INTERROGATOR_MAP = {}
    fake_models.EDITOR_MAP = {}
    fake_models.TRANSLATOR_MAP = {}
    fake_models.init = lambda: None

    fake_seed = types.ModuleType("modules.translators.seed_x_translator")
    fake_seed.LANGUAGES = {"English": "en", "Chinese": "zh"}

    fake_ip = types.ModuleType("modules.image_processing")
    fake_ip.process_foreground = lambda data, cb: {"version": 1}

    fake_utils = types.ModuleType("modules.utilities")
    fake_utils.remove_transparency = lambda img: img
    fake_utils.base_dir_path = lambda: SERVER_DIR

    stubs = {
        "flask": fake_flask,
        "flask_restful": fake_flask_restful,
        "tqdm": fake_tqdm,
        "dataclasses_json": fake_dcj,
        "models": fake_models,
        "modules.translators.seed_x_translator": fake_seed,
        "modules.image_processing": fake_ip,
        "modules.utilities": fake_utils,
    }
    patcher = mock.patch.dict(sys.modules, stubs)
    patcher.start()
    try:
        if "main" in sys.modules:
            main = importlib.reload(sys.modules["main"])
        else:
            main = importlib.import_module("main")
    except Exception:
        patcher.stop()
        raise
    return main, fake_models, fake_request, patcher


class ServerSafetyTest(unittest.TestCase):
    def setUp(self):
        self.main, self.fake_models, self.fake_request, self._patcher = _load_main()
        self.main.settings.current = self.main.settings.DEFAULT

    def tearDown(self):
        self._patcher.stop()

    def test_default_host_is_loopback(self):
        with mock.patch.object(sys, "argv", ["main.py"]):
            from modules import cmd_args

            opts = cmd_args.get_args()
        self.assertEqual(opts.host, "127.0.0.1")
        self.assertEqual(opts.port, 50051)
        self.assertIsNone(opts.allow_video_dir)

    def test_max_content_length_configured(self):
        self.assertEqual(self.main.app.config["MAX_CONTENT_LENGTH"], 128 * 1024 * 1024)

    def test_translation_cannot_evict_a_tagger_mid_prediction(self):
        entered, waiting, release = Event(), Event(), Event()
        tagger, translator = mock.Mock(), mock.Mock()
        self.fake_models.INTERROGATOR_MAP["tag"] = tagger
        self.fake_models.TRANSLATOR_MAP["tr"] = translator
        calls = []

        def predict(data, data_type):
            entered.set()
            self.assertTrue(release.wait(5))
            calls.append("prediction finished")
            raise RuntimeError("prediction failed")

        # Synchronize on the actual lock attempt. A signal before calling
        # translate_text could let prediction end before the second worker
        # even entered the runtime, leaving the exclusion check untested.
        lock = self.main._runtime._lock

        class ObservedLock:
            def __enter__(self):
                if not lock.acquire(blocking=False):
                    waiting.set()
                    if not lock.acquire(timeout=10):
                        raise TimeoutError("device lock was not released")

            def __exit__(self, *_):
                lock.release()

        tagger.predict.side_effect = predict
        tagger.stop.side_effect = lambda: calls.append("evicted")
        translator.translate.return_value = "你好"
        with (
            mock.patch.object(self.main._runtime, "_lock", ObservedLock()),
            ThreadPoolExecutor(max_workers=2) as pool,
        ):
            first = pool.submit(self.main.interrogate_image, "tag", b"x", None, {}, False)
            try:
                self.assertTrue(entered.wait(5))
                second = pool.submit(self.main.translate_text, "tr", "hello", "en", "zh", {}, False, True)
                self.assertTrue(waiting.wait(5))
                tagger.stop.assert_not_called()
            finally:
                release.set()
            with self.assertRaisesRegex(RuntimeError, "prediction failed"):
                first.result(timeout=5)
            self.assertEqual(second.result(timeout=5), "你好")
        self.assertEqual(calls, ["prediction finished", "evicted"])

    def test_parameter_types_reach_the_model_without_changing_wire_values(self):
        from modules.server_dataclasses import (
            InterrogateImageRequest, ModelAdditionalParameters, ModelParameters, ObjectDataType,
        )

        tagger = mock.Mock()
        tagger.predict.return_value = {"below": 0.34, "equal": 0.35}
        self.fake_models.INTERROGATOR_MAP["tag"] = tagger
        params = [
            ModelAdditionalParameters("threshold", "0.35", "float1", ""),
            ModelAdditionalParameters("fps", "2", "int", ""),
            ModelAdditionalParameters("cmd", "cap", "list", ""),
            ModelAdditionalParameters("prompt", "Test", "string", ""),
            ModelAdditionalParameters("split", "TRUE", "bool", ""),
            ModelAdditionalParameters("Comment", "ignored", "label", ""),
        ]
        req = InterrogateImageRequest(
            b"x", ObjectDataType.IMAGE_BYTE_ARRAY, True, False, "test.png",
            [ModelParameters("tag", params)],
        )
        response = self.main.InterrogateImage().interrogate_image(req)
        self.assertTrue(response.Success)
        self.assertEqual([tag.Tag for tag in response.Result[0].Tags], ["equal"])
        tagger.start.assert_called_once_with({
            "threshold": 0.35, "fps": 2, "cmd": "cap", "prompt": "Test", "split": "true",
        }, skip_online=True)
        self.assertEqual(params[4].Value, "TRUE")

    def test_tag_scores_keep_precision_across_evidence_and_main_thresholds(self):
        scores = {"below": 0.346, "equal": 0.35, "above": 0.354}
        evidence = self.main.extract_tag_ret(scores, 0.2)
        self.assertEqual(evidence, scores)
        direct = self.main.extract_tag_ret(scores, 0.35)
        self.assertEqual(direct, {"equal": 0.35, "above": 0.354})
        self.assertEqual(direct, {k: v for k, v in evidence.items() if v >= 0.35})

    def test_enabling_serialization_on_same_model_releases_other_models(self):
        tagger, editor, translator = mock.Mock(), mock.Mock(), mock.Mock()
        self.fake_models.INTERROGATOR_MAP["tag"] = tagger
        self.fake_models.EDITOR_MAP["edit"] = editor
        self.fake_models.TRANSLATOR_MAP["translate"] = translator
        calls = [
            (tagger, lambda serial: self.main.interrogate_image("tag", b"", None, {}, False, serial)),
            (editor, lambda serial: self.main.edit_image("edit", None, {}, False, serial)),
            (translator, lambda serial: self.main.translate_text("translate", "", "en", "zh", {}, False, serial)),
        ]
        for active, run in calls:
            with self.subTest(active=run):
                for model, start in calls:
                    model.reset_mock()
                    start(False)
                run(False)
                for model, _ in calls:
                    model.stop.assert_not_called()
                run(True)
                run(True)
                for model, _ in calls:
                    if model is active:
                        model.stop.assert_not_called()
                    else:
                        model.stop.assert_called_once_with()

    def test_serialization_retries_failed_cleanup_across_same_named_models(self):
        tagger, editor = mock.Mock(), mock.Mock()
        self.fake_models.INTERROGATOR_MAP["shared"] = tagger
        self.fake_models.EDITOR_MAP["shared"] = editor
        self.main.edit_image("shared", None, {}, False)
        tagger.start.side_effect = RuntimeError("partial load")
        with self.assertRaisesRegex(RuntimeError, "partial load"):
            self.main.interrogate_image("shared", b"", None, {}, False)

        tagger.stop.side_effect = [RuntimeError("failed cleanup"), None]
        with self.assertRaisesRegex(RuntimeError, "failed cleanup"):
            self.main.edit_image("shared", None, {}, False, serialize_vram=True)
        editor.start.assert_called_once()
        self.main.edit_image("shared", None, {}, False, serialize_vram=True)
        self.main.edit_image("shared", None, {}, False, serialize_vram=True)
        self.assertEqual(tagger.stop.call_count, 2)
        self.assertEqual(editor.start.call_count, 3)
        editor.stop.assert_not_called()

    def test_keep_in_memory_preserves_tracking_without_suppressing_stop_hooks(self):
        settings = self.main.settings
        tagger, editor = mock.Mock(), mock.Mock()
        self.fake_models.INTERROGATOR_MAP["tag"] = tagger
        self.fake_models.EDITOR_MAP["edit"] = editor

        def unload():
            if not settings.current.interrogator_keep_in_memory:
                resident.clear()

        tagger.stop.side_effect = unload
        keep = settings.current._replace(interrogator_keep_in_memory=True)
        for cleanup in ("serialize", "unload_all"):
            with self.subTest(cleanup=cleanup):
                tagger.reset_mock()
                resident = ["weights"]
                self.main.interrogate_image("tag", b"", None, {}, False)
                with mock.patch.object(settings, "current", keep):
                    if cleanup == "serialize":
                        self.main.edit_image("edit", None, {}, False, serialize_vram=True)
                    else:
                        self.main._unload_all_models_locked()
                    tagger.stop.assert_called_once_with()
                    self.assertEqual(resident, ["weights"])
                self.main.edit_image("edit", None, {}, False, serialize_vram=True)
                self.assertEqual(resident, [])

    def test_joycaption_loads_on_configured_input_device(self):
        # Avoid importing unrelated model dependencies in interrogators/__init__.
        package = types.ModuleType("modules.interrogators")
        package.__path__ = [str(SERVER_DIR / "modules" / "interrogators")]
        transformers = mock.Mock()
        devices = mock.Mock()
        with mock.patch.dict(sys.modules, {
            "modules.interrogators": package,
            "modules.devices": devices,
            "modules.paths": mock.Mock(),
            "torch": mock.Mock(),
            "transformers": transformers,
        }):
            from modules.interrogators.joycaption_captioning import JoyCaptionCaptioning

            for device in ("cuda:1", "cpu"):
                with self.subTest(device=device):
                    devices.device = device
                    JoyCaptionCaptioning("repo").load("caption", False)
                    loader = transformers.LlavaForConditionalGeneration.from_pretrained
                    self.assertEqual(loader.call_args.kwargs["device_map"], device)

    @mock.patch.dict(sys.modules, {"modules.interrogators": mock.Mock()})
    def test_caption_requests_leave_defaults_and_model_metadata_unchanged(self):
        from modules import captioning

        commands = ["default", "custom"]
        video_params = {"fps": 4, "max_frames": 10, "min_pixels": 16, "max_pixels": 64}
        video_defaults = ("base", False, 1, -1, -1, -1)
        video_override = ("private", True, 4, 10, 16, 64)
        cases = [
            (captioning.Florence2("f", commands, "base", False, "florence2"),
             {"cmd": "custom", "prompt": "private"},
             ("custom", "private", True), ("default", "base", False)),
            (captioning.Moondream2("m", commands, "base", False, "moondream2"),
             {"cmd": "custom", "query": "private"},
             ("custom", "private", True), ("default", "base", False)),
            (captioning.JoyCaption("j", "base", False, "joycaption"),
             {"query": "private"}, ("private", True), ("base", False)),
            (captioning.Qwen25Caption("q", "base", False, True, "qwen25"),
             {"query": "private", **video_params}, video_override, video_defaults),
            (captioning.KeyeCaption("k", "base", False, True, "keye"),
             {"query": "private", **video_params}, video_override, video_defaults),
        ]
        for model, params, override, defaults in cases:
            with self.subTest(model=model.type):
                self.fake_models.INTERROGATOR_MAP[model.name()] = model
                metadata = self.main.taggers_params(model.name()).Parameters
                self.assertTrue(metadata)
                for unload in (False, True):
                    model.start({**params, "split": "true"}, skip_online=True)
                    model.interrogator.load.assert_called_with(*override, skip_online=True)
                    self.assertEqual(self.main.taggers_params(model.name()).Parameters, metadata)
                    if unload:
                        model.stop()
                    model.start({})
                    model.interrogator.load.assert_called_with(*defaults, skip_online=False)

    def test_malformed_json_returns_400(self):
        self.fake_request._json = None
        for cls in (
            self.main.GetModelParams,
            self.main.SetCustomSystemPrompt,
            self.main.InterrogateImage,
            self.main.EditImage,
            self.main.TranslateText,
        ):
            _body, status = cls().post()
            self.assertEqual(status, 400, msg=cls.__name__)

    def test_video_path_rejected_by_default_and_outside_allowlist(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            video = tmp_path / "clip.mp4"
            video.write_bytes(b"video")

            self.main.ALLOW_VIDEO_DIR = None
            with self.assertRaisesRegex(ValueError, "disabled"):
                self.main._validate_video_path(str(video).encode("utf-8"))

            allowed = tmp_path / "allowed"
            allowed.mkdir()
            self.main.ALLOW_VIDEO_DIR = str(allowed)
            with self.assertRaisesRegex(ValueError, "allow-video-dir"):
                self.main._validate_video_path(str(video).encode("utf-8"))

            ok = allowed / "ok.mp4"
            ok.write_bytes(b"video")
            self.assertEqual(
                self.main._validate_video_path(str(ok).encode("utf-8")),
                str(ok.resolve()),
            )

    def test_oom_retries_once_without_recursion(self):
        calls = []

        class AlwaysOom:
            threshold = 0.5

            def start(self, params, skip_online=False):
                pass

            def stop(self):
                calls.append("stop")

            def predict(self, data_object, data_type):
                calls.append("predict")
                raise RuntimeError("CUDA out of memory")

        self.fake_models.INTERROGATOR_MAP["m1"] = AlwaysOom()
        from modules.server_dataclasses import (
            InterrogateImageRequest,
            ModelParameters,
            ObjectDataType,
        )

        req = InterrogateImageRequest(
            DataObject=b"img",
            DataType=ObjectDataType.IMAGE_BYTE_ARRAY,
            SkipInternetRequests=False,
            SerializeVramUsage=False,
            FileName="test.png",
            Models=[ModelParameters(ModelName="m1", AdditionalParameters=[])],
        )
        resp = self.main.InterrogateImage().interrogate_image(req)
        self.assertFalse(resp.Success)
        self.assertIn("out of memory", resp.ErrorMessage.lower())
        self.assertEqual(calls.count("predict"), 2)
        self.assertGreaterEqual(calls.count("stop"), 1)

    def test_edit_image_returning_same_image_object_saves_rgb_input(self):
        class InPlaceEditor:
            def start(self, params, skip_online=False):
                pass

            def stop(self):
                pass

            def predict(self, image):
                alpha = Image.new("L", image.size, 255)
                image.putalpha(alpha)
                return image

        self.fake_models.EDITOR_MAP["rmbg"] = InPlaceEditor()
        from modules.server_dataclasses import EditImageRequest, ModelParameters

        buf = io.BytesIO()
        Image.new("RGB", (8, 8), (10, 20, 30)).save(buf, format="PNG")
        req = EditImageRequest(
            Image=buf.getvalue(),
            SkipInternetRequests=False,
            SerializeVramUsage=False,
            FileName="rgb.png",
            Model=ModelParameters(ModelName="rmbg", AdditionalParameters=[]),
        )
        resp = self.main.EditImage().edit_image(req)
        self.assertTrue(resp.Success)
        self.assertGreater(len(resp.Image), 0)

    def test_translate_oom_retries_once_without_recursion(self):
        calls = []

        class AlwaysOomTranslator:
            def start(self, params, skip_online=False):
                pass

            def stop(self):
                calls.append("stop")

            def translate(self, text, from_lang, to_lang):
                calls.append("translate")
                raise RuntimeError("CUDA out of memory")

        self.fake_models.TRANSLATOR_MAP["t1"] = AlwaysOomTranslator()
        from modules.server_dataclasses import ModelParameters, TranslateRequest

        req = TranslateRequest(
            Text="hello",
            FromLang="English",
            ToLang="Chinese",
            SkipInternetRequests=False,
            SerializeVramUsage=False,
            Model=ModelParameters(ModelName="t1", AdditionalParameters=[]),
        )
        resp = self.main.TranslateText().translate_text(req)
        self.assertFalse(resp.Success)
        self.assertIn("out of memory", resp.ErrorMessage.lower())
        self.assertEqual(calls.count("translate"), 2)
        self.assertGreaterEqual(calls.count("stop"), 1)


if __name__ == "__main__":
    unittest.main()
