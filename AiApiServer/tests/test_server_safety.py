import importlib
import sys
import types
from pathlib import Path

import pytest

SERVER_DIR = Path(__file__).resolve().parents[1]
if str(SERVER_DIR) not in sys.path:
    sys.path.insert(0, str(SERVER_DIR))


def _load_main(monkeypatch):
    fake_models = types.ModuleType("models")
    fake_models.INTERROGATOR_MAP = {}
    fake_models.EDITOR_MAP = {}
    fake_models.TRANSLATOR_MAP = {}
    fake_models.init = lambda: None
    monkeypatch.setitem(sys.modules, "models", fake_models)

    fake_seed = types.ModuleType("modules.translators.seed_x_translator")
    fake_seed.LANGUAGES = {"English": "en", "Chinese": "zh"}
    monkeypatch.setitem(sys.modules, "modules.translators.seed_x_translator", fake_seed)

    fake_ip = types.ModuleType("modules.image_processing")
    fake_ip.process_foreground = lambda data, cb: {"version": 1}
    monkeypatch.setitem(sys.modules, "modules.image_processing", fake_ip)

    fake_utils = types.ModuleType("modules.utilities")
    fake_utils.remove_transparency = lambda img: img
    monkeypatch.setitem(sys.modules, "modules.utilities", fake_utils)

    if "main" in sys.modules:
        return importlib.reload(sys.modules["main"]), fake_models
    return importlib.import_module("main"), fake_models


def test_default_host_is_loopback(monkeypatch):
    monkeypatch.setattr(sys, "argv", ["main.py"])
    from modules import cmd_args

    opts = cmd_args.get_args()
    assert opts.host == "127.0.0.1"
    assert opts.port == 50051
    assert opts.allow_video_dir is None


def test_max_content_length_configured(monkeypatch):
    main, _ = _load_main(monkeypatch)
    assert main.app.config["MAX_CONTENT_LENGTH"] == 128 * 1024 * 1024


def test_malformed_json_returns_400(monkeypatch):
    main, _ = _load_main(monkeypatch)
    client = main.app.test_client()
    for path in (
        "/getmodelparams",
        "/setcustomsystemprompt",
        "/interrogateimage",
        "/editimage",
        "/translate",
    ):
        resp = client.post(path, data="not-json", content_type="application/json")
        assert resp.status_code == 400


def test_video_path_rejected_by_default_and_outside_allowlist(monkeypatch, tmp_path):
    main, _ = _load_main(monkeypatch)
    video = tmp_path / "clip.mp4"
    video.write_bytes(b"video")

    main.ALLOW_VIDEO_DIR = None
    with pytest.raises(ValueError, match="disabled"):
        main._validate_video_path(str(video).encode("utf-8"))

    allowed = tmp_path / "allowed"
    allowed.mkdir()
    main.ALLOW_VIDEO_DIR = str(allowed)
    with pytest.raises(ValueError, match="allow-video-dir"):
        main._validate_video_path(str(video).encode("utf-8"))

    ok = allowed / "ok.mp4"
    ok.write_bytes(b"video")
    assert main._validate_video_path(str(ok).encode("utf-8")) == str(ok.resolve())


def test_oom_retries_once_without_recursion(monkeypatch):
    main, fake_models = _load_main(monkeypatch)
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

    fake_models.INTERROGATOR_MAP["m1"] = AlwaysOom()
    from modules.server_dataclasses import (
        InterrogateImageRequest,
        ModelConfig,
        ObjectDataType,
    )

    req = InterrogateImageRequest(
        DataObject=b"img",
        DataType=ObjectDataType.IMAGE_BYTE_ARRAY,
        Models=[ModelConfig(ModelName="m1")],
        SerializeVramUsage=False,
    )
    resp = main.InterrogateImage().interrogate_image(req)
    assert resp.Success is False
    assert "out of memory" in resp.ErrorMessage.lower()
    assert calls.count("predict") == 2
    assert calls.count("stop") >= 1


def test_edit_image_returning_same_image_object_saves_rgb_input(monkeypatch):
    import io
    from PIL import Image

    main, fake_models = _load_main(monkeypatch)

    class InPlaceEditor:
        def start(self, params, skip_online=False):
            pass

        def stop(self):
            pass

        def predict(self, image):
            alpha = Image.new("L", image.size, 255)
            image.putalpha(alpha)
            return image

    fake_models.EDITOR_MAP["rmbg"] = InPlaceEditor()
    from modules.server_dataclasses import EditImageRequest, ModelConfig

    buf = io.BytesIO()
    Image.new("RGB", (8, 8), (10, 20, 30)).save(buf, format="PNG")
    req = EditImageRequest(
        FileName="rgb.png",
        Image=buf.getvalue(),
        Model=ModelConfig(ModelName="rmbg"),
        SerializeVramUsage=False,
    )
    resp = main.EditImage().edit_image(req)
    assert resp.Success is True
    assert len(resp.Image) > 0


def test_translate_oom_retries_once_without_recursion(monkeypatch):
    main, fake_models = _load_main(monkeypatch)
    calls = []

    class AlwaysOomTranslator:
        def start(self, params, skip_online=False):
            pass

        def stop(self):
            calls.append("stop")

        def translate(self, text, from_lang, to_lang):
            calls.append("translate")
            raise RuntimeError("CUDA out of memory")

    fake_models.TRANSLATOR_MAP["t1"] = AlwaysOomTranslator()
    from modules.server_dataclasses import ModelConfig, TranslateRequest

    req = TranslateRequest(
        Text="hello",
        FromLang="English",
        ToLang="Chinese",
        Model=ModelConfig(ModelName="t1"),
        SerializeVramUsage=False,
    )
    resp = main.TranslateText().translate_text(req)
    assert resp.Success is False
    assert "out of memory" in resp.ErrorMessage.lower()
    assert calls.count("translate") == 2
    assert calls.count("stop") >= 1
