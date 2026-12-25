import importlib
import io
import logging
import sys
import tempfile
import types
import unittest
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
