"""Exercise real Flask routes and wire dataclasses without importing model weights."""

import ast
import base64
import importlib
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

SERVER_DIR = Path(__file__).resolve().parents[1]


def literal_setting(source, name):
    """Read catalog values without importing torch or downloading weights."""
    tree = ast.parse((SERVER_DIR / source).read_text(encoding="utf-8"))
    for node in tree.body:
        if isinstance(node, ast.Assign) and any(
            isinstance(target, ast.Name) and target.id == name for target in node.targets
        ):
            return ast.literal_eval(node.value)
    raise AssertionError(f"{name} missing from {source}")


class HttpContractTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tagger = mock.Mock(type="wd", threshold=0.35)
        cls.translator = mock.Mock(type="seedx")
        catalog = SimpleNamespace(
            INTERROGATOR_MAP={"tag": cls.tagger}, EDITOR_MAP={},
            TRANSLATOR_MAP={"translate": cls.translator},
        )
        # Keep Flask, REST dispatch, dataclasses_json and ModelRuntime real.
        # Seed X normally imports torch and transformers to publish LANGUAGES.
        cls.enterClassContext(mock.patch.dict(sys.modules, {
            "models": catalog,
            "modules.translators.seed_x_translator": SimpleNamespace(
                LANGUAGES=literal_setting("modules/translators/seed_x_translator.py", "LANGUAGES"),
            ),
        }))
        cls.enterClassContext(mock.patch.object(sys, "path", [str(SERVER_DIR), *sys.path]))
        from modules import settings
        with mock.patch.object(settings, "load"):
            cls.server = importlib.import_module("main")
        cls.server.app.testing = True

    def setUp(self):
        self.client = self.server.app.test_client()
        self.tagger.reset_mock()
        self.translator.reset_mock()

    def post(self, endpoint, payload):
        response = self.client.post(endpoint, json=payload)
        self.assertEqual(response.status_code, 200, response.data)
        body = response.get_json()
        self.assertTrue(body["Success"], body["ErrorMessage"])
        return body

    def test_model_parameters_keep_wire_names_and_types(self):
        body = self.post("/getmodelparams", {"Name": "tag"})
        self.assertEqual(body["Type"], "wd")
        self.assertEqual(body["Parameters"], [
            {"Key": "threshold", "Value": "0.35", "Type": "float1", "Comment": ""},
        ])

    def test_interrogate_decodes_image_and_parameters_and_preserves_scores(self):
        self.tagger.predict.return_value = {"ignored": 0.19, "kept": 0.346, "boundary": 0.2}
        data = b"\x89PNG\r\n\x1a\n"
        body = self.post("/interrogateimage", {
            "FileName": "test.png",
            "DataObject": base64.b64encode(data).decode("ascii"),
            "DataType": 1,
            "SkipInternetRequests": True,
            "SerializeVramUsage": False,
            "Models": [{"ModelName": "tag", "AdditionalParameters": [
                {"Key": "threshold", "Value": "0.2", "Type": "float1", "Comment": ""},
            ]}],
        })
        self.tagger.start.assert_called_once_with({"threshold": 0.2}, skip_online=True)
        self.tagger.predict.assert_called_once_with(data, self.server.ObjectDataType.IMAGE_BYTE_ARRAY)
        self.assertEqual(body["Result"], [{"ModelName": "tag", "Tags": [
            {"Tag": "kept", "Probability": 0.346}, {"Tag": "boundary", "Probability": 0.2},
        ]}])

    def test_translate_forwards_offline_flag_and_returns_unicode(self):
        self.translator.translate.return_value = "白猫"
        for offline in (True, False):
            with self.subTest(offline=offline):
                self.translator.reset_mock()
                body = self.post("/translate", {
                    "Text": "white cat", "FromLang": "English", "ToLang": "Chinese",
                    "SkipInternetRequests": offline, "SerializeVramUsage": True,
                    "Model": {"ModelName": "translate", "AdditionalParameters": []},
                })
                self.translator.start.assert_called_once_with({}, skip_online=offline)
                self.translator.translate.assert_called_once_with("white cat", "English", "Chinese")
                self.assertEqual(body["TranslatedText"], "白猫")

    def test_documented_requests_use_registered_routes_and_models(self):
        """Replay the actual HTTP scratch file, keeping Flask and codecs real."""
        import io
        import json
        import re
        from urllib.parse import urlsplit

        from PIL import Image
        from modules import cmd_args, settings

        def models_for(name, kind, predict=None):
            entries = {}
            for index, repo in enumerate(literal_setting("models.py", name)):
                model = mock.Mock(type=kind, repo_name=repo, video_supported=False)
                if kind == "wd":
                    model.threshold = thresholds[index]
                model.predict.side_effect = predict
                model.translate.return_value = "白猫"
                entries[repo] = model
            return entries

        def tag(raw, data_type):
            self.assertEqual(data_type, self.server.ObjectDataType.IMAGE_BYTE_ARRAY)
            with Image.open(io.BytesIO(raw)) as image:
                image.load()
            return {"sample": 0.95}

        thresholds = literal_setting("models.py", "WD_TAGGER_THRESHOLDS")
        models = self.server.models
        self.enterContext(mock.patch.multiple(
            models, create=True, MODEL_METADATA={}, MODEL_CATEGORIES=literal_setting("models.py", "MODEL_CATEGORIES"),
            INTERROGATOR_MAP=models_for("WD_TAGGER_NAMES", "wd", tag),
            EDITOR_MAP=models_for("BG_REMOVAL", "rmbg2", lambda image: image.convert("RGBA")),
            TRANSLATOR_MAP=models_for("SEED_X", "seedx"),
        ))
        self.enterContext(mock.patch.object(settings, "current", settings.DEFAULT))
        self.addCleanup(self.server._runtime._started.clear)
        with mock.patch.object(sys, "argv", ["main.py"]):
            defaults = cmd_args.get_args()

        seen = set()
        guide = (SERVER_DIR / "API.md").read_text(encoding="utf-8")
        documented = set(re.findall(r"`([A-Za-z_]+)`", guide))
        source = (SERVER_DIR / "test.http").read_text(encoding="utf-8")
        for section in re.split(r"^###.*$", source, flags=re.MULTILINE):
            request = "\n".join(line for line in section.splitlines() if not line.startswith("#")).strip()
            if not request:
                continue
            head, _, body = request.partition("\n\n")
            line, *headers = head.splitlines()
            method, url = line.split()
            route = urlsplit(url)
            with self.subTest(request=line):
                self.assertEqual((route.scheme, route.hostname, route.port),
                                 ("http", defaults.host, defaults.port))
                path = route.path
                seen.add((method, path))
                if method == "POST":
                    self.assertIn("Content-Type: application/json", headers)
                    payload = json.loads(body)
                    if path == "/interrogateimage":
                        self.assertTrue(payload["Models"])
                        self.assertEqual(payload["DataType"], 1)
                    if path in ("/interrogateimage", "/editimage"):
                        self.assertTrue(payload["FileName"])
                response = self.client.open(
                    route.path + ("?" + route.query if route.query else ""),
                    method=method, data=body, headers=[h.split(": ", 1) for h in headers],
                )
                self.assertEqual(response.status_code, 200, response.data)
                result = response.get_json()
                self.assertFalse(result.keys() - documented, f"API.md missing response fields for {path}: "
                                 f"{result.keys() - documented}")
                if path in ("/getconfig", "/listmodelsbytype"):
                    self.assertTrue(result["Interrogators"])
                    if path == "/listmodelsbytype":
                        self.assertEqual(result["Editors"], [])
                        self.assertEqual(result["Translators"], [])
                elif path == "/translate":
                    self.assertTrue(result["Success"], result)
                    self.assertEqual(result["TranslatedText"], "白猫")
                elif path == "/setcustomsystemprompt":
                    self.assertEqual(result, {})
                    self.assertEqual(settings.current.custom_system_prompt, payload["Prompt"])
                elif path.startswith("/v1/"):
                    self.assertEqual(result["version"], 1)
                    if path.endswith("/foreground"):
                        self.assertEqual(result["mime_type"], "image/png")
                        self.assertIn("foreground_bounds", result)
                    else:
                        self.assertTrue(result["foreground_models"])
                else:
                    self.assertTrue(result["Success"], result)
                    if path == "/interrogateimage":
                        self.assertEqual(result["Result"][0]["Tags"][0]["Tag"], "sample")
                    if path == "/editimage":
                        with Image.open(io.BytesIO(base64.b64decode(result["Image"]))) as image:
                            self.assertEqual(image.mode, "RGBA")

        expected = {(method, rule.rule) for rule in self.server.app.url_map.iter_rules()
                    if rule.endpoint != "static"
                    for method in rule.methods - {"OPTIONS", "HEAD"}}
        legacy = "/setcustomsustemprompt"
        self.assertEqual(seen | {("POST", legacy)}, expected)
        self.assertIn(f"`POST {legacy}`", guide)
        alias = self.client.post(legacy, json={"Prompt": "legacy"})
        self.assertEqual(alias.status_code, 200)
        self.assertEqual(settings.current.custom_system_prompt, "legacy")

    def wd_backend(self):
        """Use both real WD layers, replacing only heavyweight dependencies."""
        import io
        from PIL import Image
        import modules

        session = mock.Mock()
        session.get_inputs.return_value = [SimpleNamespace(shape=(1, 2, 2, 3), name="image")]
        session.get_outputs.return_value = [SimpleNamespace(shape=(1, 5), name="tags")]
        scores = mock.MagicMock()
        scores.shape = (1, 5)
        scores[0].astype.return_value = [0.0, 0.0, 0.0, 0.0, 0.92]
        session.run.return_value = [scores]
        csv = mock.MagicMock()
        csv.return_value["name"].tolist.return_value = ["r1", "r2", "r3", "r4", "cat"]
        hub = mock.Mock()
        hub._CACHED_NO_EXIST = object()
        hub.try_to_load_from_cache.side_effect = lambda _, filename, **kw: (
            "model.onnx" if filename == "model.onnx" else None
        )
        hub.hf_hub_download.return_value = "labels.csv"
        interrogators = SimpleNamespace(
            __spec__=None, __path__=[str(SERVER_DIR / "modules" / "interrogators")],
            DepDanbooruTagger=mock.Mock(),
        )
        self.enterContext(mock.patch.dict(sys.modules, {
            "modules.interrogators": interrogators,
            "numpy": mock.MagicMock(),
            "onnxruntime": SimpleNamespace(InferenceSession=mock.Mock(return_value=session)),
            "huggingface_hub": hub,
            "pandas": SimpleNamespace(read_csv=csv),
        }))
        self.enterContext(mock.patch.multiple(
            modules, create=True, devices=mock.Mock(), launch=mock.Mock(),
            paths=SimpleNamespace(setting_model_path="unused"),
        ))
        from modules.interrogators.waifu_diffusion_tagger import WaifuDiffusionTagger
        interrogators.WaifuDiffusionTagger = WaifuDiffusionTagger
        from modules.tagger import WaifuDiffusion
        wd = WaifuDiffusion("test-repo", 0.35, "wd")
        self.addCleanup(self.server._runtime._started.discard, wd)
        self.enterContext(mock.patch.dict(self.server.models.INTERROGATOR_MAP, {"wd": wd}))
        image = io.BytesIO()
        Image.new("RGB", (2, 2)).save(image, "PNG")
        payload = {
            "FileName": "test.png", "DataType": 1,
            "DataObject": base64.b64encode(image.getvalue()).decode("ascii"),
            "SkipInternetRequests": False, "SerializeVramUsage": False,
            "Models": [{"ModelName": "wd", "AdditionalParameters": []}],
        }

        def predict():
            return self.client.post("/interrogateimage", json=payload).get_json()

        return predict, hub, scores, csv

    def test_wd_retries_label_download_after_partial_load(self):
        predict, hub, _, _ = self.wd_backend()
        hub.hf_hub_download.side_effect = [OSError("interrupted"), "labels.csv"]
        self.assertFalse(predict()["Success"])
        result = predict()
        self.assertTrue(result["Success"], result)
        self.assertEqual(result["Result"][0]["Tags"], [{"Tag": "cat", "Probability": 0.92}])
        self.assertEqual(hub.hf_hub_download.call_count, 2)

    def test_wd_rejects_missing_labels_and_mismatched_scores(self):
        predict, _, scores, csv = self.wd_backend()
        names = ["r1", "r2", "r3", "r4", "cat"]
        csv.return_value["name"].tolist.side_effect = [[], names + ["extra"], names]
        self.assertFalse(predict()["Success"])
        self.assertFalse(predict()["Success"])
        scores.shape = (1, 4)
        scores[0].astype.return_value = [0.0] * 4
        self.assertFalse(predict()["Success"])

    def test_wd_marks_only_verified_threshold_misses(self):
        predict, _, scores, _ = self.wd_backend()
        scores[0].astype.return_value = [0.0] * 4 + [0.1]
        body = predict()
        self.assertTrue(body["Success"], body)
        self.assertEqual(body["Result"], [{"ModelName": "wd", "Tags": [], "FilteredByThreshold": True}])
        scores[0].astype.return_value = [0.0] * 4 + [float("nan")]
        self.assertFalse(predict()["Success"])

    def test_wd_rejects_out_of_range_probabilities_before_thresholding(self):
        predict, _, scores, _ = self.wd_backend()
        for score in (-1.0, 1.01):
            with self.subTest(score=score):
                scores[0].astype.return_value = [0.0] * 4 + [score]
                body = predict()
                self.assertFalse(body["Success"])
                self.assertEqual(body["Result"], [])
        for score in (0.0, 1.0):
            with self.subTest(score=score):
                scores[0].astype.return_value = [0.0] * 4 + [score]
                body = predict()
                self.assertTrue(body["Success"], body)
                self.assertEqual(body["Result"][0].get("FilteredByThreshold", False), score == 0.0)
