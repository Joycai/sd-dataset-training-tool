import sys
import unittest
from pathlib import Path
from unittest import mock


class SeedXLoaderTest(unittest.TestCase):
    def setUp(self):
        self.cache = Path("custom-cache")
        self.transformers = mock.Mock()
        stubs = {
            "transformers": self.transformers,
            "torch": mock.Mock(**{"cuda.is_available.return_value": False}),
            "AiApiServer.modules.devices": mock.Mock(device="cpu"),
            "AiApiServer.modules.settings": mock.Mock(),
            "AiApiServer.modules.paths": mock.Mock(setting_model_path=self.cache),
        }
        with mock.patch.dict(sys.modules, stubs):
            from AiApiServer.modules.translators import seed_x_translator

            self.translator = seed_x_translator("test-repo")
        self.load_model = self.transformers.AutoModelForCausalLM.from_pretrained
        self.load_tokenizer = self.transformers.AutoTokenizer.from_pretrained

    def test_offline_model_and_tokenizer_share_cache_and_are_reused(self):
        self.translator.load(skip_online=True)
        self.translator.load(skip_online=True)
        for loader in (self.load_model, self.load_tokenizer):
            loader.assert_called_once()
            self.assertEqual(loader.call_args.args, ("test-repo",))
            self.assertEqual(loader.call_args.kwargs["cache_dir"], self.cache)
            self.assertIs(loader.call_args.kwargs["local_files_only"], True)

    def test_tokenizer_failure_leaves_no_partial_state_and_retry_succeeds(self):
        tokenizer = mock.Mock(pad_token_id=None, eos_token_id=42)
        self.load_tokenizer.side_effect = [OSError("missing tokenizer"), tokenizer]
        with self.assertRaisesRegex(OSError, "missing tokenizer"):
            self.translator.load(skip_online=True)
        self.assertIsNone(self.translator.model)
        self.assertIsNone(self.translator.tokenizer)

        self.translator.load(skip_online=False)
        self.assertIs(self.translator.model, self.load_model.return_value.to.return_value)
        self.assertIs(self.translator.tokenizer, tokenizer)
        self.assertEqual(tokenizer.pad_token_id, 42)
        self.assertIs(self.load_tokenizer.call_args.kwargs["local_files_only"], False)

    def test_model_failure_does_not_publish_tokenizer(self):
        self.load_model.side_effect = [OSError("missing weights"), mock.Mock()]
        with self.assertRaisesRegex(OSError, "missing weights"):
            self.translator.load(skip_online=True)
        self.assertIsNone(self.translator.model)
        self.assertIsNone(self.translator.tokenizer)

        self.translator.load(skip_online=True)
        self.assertIsNotNone(self.translator.model)
        self.assertIsNotNone(self.translator.tokenizer)
