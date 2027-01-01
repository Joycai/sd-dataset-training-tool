"""Exercise documentation checks in a small checkout, independent of network and GPU."""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tool import check_docs as docs


class DocsTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        subprocess.run(["git", "init", "-q", str(self.root)], check=True)
        self.write("pubspec.yaml", "environment:\n  flutter: 3.50.3\n")
        self.write(
            "AiApiServer/modules/cmd_args.py",
            """
parser.add_argument("--host", default="127.0.0.1")
parser.add_argument("--port", type=int, default=50051)
""",
        )
        for p in docs.SETUP:
            self.write(p, "# Dataset Toolkit\nDefault 127.0.0.1:50051\n")
        for p in (docs.INDEX, "docs/README.md", "docs/TESTING.md", "docs/ARCHITECTURE.md"):
            self.write(p, "# Docs\n")
        for lang in range(2):
            readme, home, *pages = [pair[lang] for pair in docs.PAIRS]
            self.append(readme, f"[other]({docs.PAIRS[0][1 - lang]}) [wiki]({home}) [docs](docs/README.md)")
            other = docs.PAIRS[1][1 - lang]
            self.write(home, "# Home\n" + " ".join(f"[page]({Path(p).name})" for p in [other, *pages]))
            for p in pages:
                self.write(p, "# Guide\n<!-- section: setup -->\n## Setup\n### Install\n")

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def append(self, name, text):
        with (self.root / name).open("a", encoding="utf-8") as file:
            file.write("\n" + text + "\n")

    def test_untracked_pages_unicode_links_anchors_and_example_code(self):
        self.write("docs/指南.md", "# Guide\n## File names\n")
        self.append(
            "README.md",
            """
[Guide](docs/%E6%8C%87%E5%8D%97.md#file-names)
[site](https://example.test/remote)
`[literal](absent)`
```md
[example](absent)
```
""",
        )
        self.assertEqual(docs.check(self.root), [])

    def test_missing_files_images_and_fragments(self):
        self.append(
            "README.md",
            """
![screen](docs/no.png)
<img src="./missing.jpg">
[link]: docs/no.md
[typo](docs/TESTING.md#missing)
[escape](../private.md)
""",
        )
        errors = docs.check(self.root)
        self.assertEqual(len(errors), 5, errors)
        for target in ("no.png", "missing.jpg", "no.md", "#missing", "../private.md"):
            self.assertIn(target, "\n".join(errors))

    def test_original_stale_sdk_badge_and_plain_text(self):
        self.append("README.en.md", "Framework-Flutter_3.47.8-02569B")
        self.append("wiki/入门指南-CN.md", "使用 **Flutter 3.47.8**")
        self.append(docs.INDEX, "Flutter SDK (3.47.8)")
        self.append("README.md", "Flutter v3.47.8")
        self.assertEqual(sum("3.47.8 differs" in e for e in docs.check(self.root)), 4)

    def test_current_repository_web_links_are_checked_offline(self):
        self.append(
            "AiApiServer/README.md",
            "[Setup](https://github.com/Joycai/sd-dataset-training-tool/blob/main/docs/absent.md)",
        )
        self.assertIn("missing path docs/absent.md", "\n".join(docs.check(self.root)))

    def test_explicit_lan_binding_is_allowed_but_invalid_ports_are_not(self):
        self.append("README.md", "python main.py --host 192.168.1.20 --port 50051")
        self.assertEqual(docs.check(self.root), [])
        self.append("README.md", "默认 0.0.0.0:50051（可以通过 --host 配置）")
        self.append("README.md", "python main.py --port ABC\npython main.py --port=65536")
        errors = docs.check(self.root)
        self.assertEqual(sum("invalid --port" in e for e in errors), 2)
        self.assertIn("wildcard binding", "\n".join(errors))

    def test_original_binding_error_fails_even_if_client_url_is_correct(self):
        self.append("docs/ENVIRONMENT_GUIDE.md", "python main.py # 监听 0.0.0.0:50051")
        self.append("AiApiServer/README.md", "python main.py --bad-option 1")
        self.append("AiApiServer/API.md", "Default 127.0.0.1:9000")
        errors = "\n".join(docs.check(self.root))
        for problem in ("wildcard binding", "--bad-option", "127.0.0.1:9000"):
            self.assertIn(problem, errors)

    def test_defaults_follow_parser_and_manifest(self):
        self.write("pubspec.yaml", "environment:\n  flutter: 4.0.1\n")
        self.append("README.md", "Flutter SDK | **3.50.3**")
        self.append("AiApiServer/modules/cmd_args.py", "parser.add_argument('--port', default=60000)")
        errors = "\n".join(docs.check(self.root))
        self.assertIn("4.0.1", errors)
        self.assertIn("127.0.0.1:60000", errors)

    def test_renamed_or_missing_section_and_nested_heading(self):
        self.write("wiki/Settings-EN.md", "# Guide\n<!-- section: moved -->\n## Setup\n### Install")
        self.append("wiki/Usage-Guide-EN.md", "#### Extra")
        self.append("wiki/Getting-Started-EN.md", "## Missing marker")
        errors = "\n".join(docs.check(self.root))
        self.assertIn("Settings-EN.md: heading levels or section IDs differ", errors)
        self.assertIn("Usage-Guide-EN.md: heading levels or section IDs differ", errors)
        self.assertIn("missing section ID", errors)

    def test_missing_home_links_and_unlisted_plans(self):
        self.write("wiki/Home-CN.md", "# Home")
        self.write("docs/plans/archive.md", "Flutter 3.47.8")
        errors = "\n".join(docs.check(self.root))
        self.assertIn("missing navigation link", errors)
        self.assertIn("unlisted plan", errors)
        self.assertNotIn("3.47.8 differs", errors)
