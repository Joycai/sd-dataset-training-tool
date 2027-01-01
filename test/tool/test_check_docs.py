"""Exercise documentation checks in a small checkout, independent of network and GPU."""

import re
import subprocess
import sys
import tempfile
import unittest
from fnmatch import fnmatchcase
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
        for name in (
            "AiApiServer/modules/cmd_args.py",
            "AiApiServer/test.http",
            "lib/state/editor_session.dart",
            "lib/state/tag_ops.dart",
        ):
            self.write(name, (docs.ROOT / name).read_text(encoding="utf-8"))
        for p in docs.SETUP:
            self.write(p, "# Dataset Toolkit\nDefault 127.0.0.1:50051\n")
        self.copy_guide("AiApiServer/API.md")
        for p in (docs.INDEX, "docs/README.md", "docs/TESTING.md", "docs/ARCHITECTURE.md"):
            self.write(p, "# Docs\n")
        for lang in range(2):
            readme, home, *pages = [pair[lang] for pair in docs.PAIRS]
            self.copy_guide(readme)
            self.append(readme, f"[other]({docs.PAIRS[0][1 - lang]}) [wiki]({home}) [docs](docs/README.md)")
            other = docs.PAIRS[1][1 - lang]
            self.write(home, "# Home\n" + " ".join(f"[page]({Path(p).name})" for p in [other, *pages]))
            for p in pages:
                self.copy_guide(p)

    def copy_guide(self, name):
        # Keep real technical claims but omit links to files outside the fixture.
        text = (docs.ROOT / name).read_text(encoding="utf-8")
        text = re.sub(r"\]\([^)]+\)", "]", text)
        self.write(name, re.sub(r"<(?:a|img)\s[^>]*>", "", text))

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

    def test_anchor_targets_exclude_fenced_code_but_keep_heading_literals(self):
        self.append(
            "docs/TESTING.md",
            """
~~~sh
# fake
<a id="hidden"></a>
~~~
````md
```
# also-fake
````
## Real `code-title`
[Bad](#fake) [HTML](#hidden) [Bad](#also-fake) [Good](#real-code-title)
""",
        )
        errors = docs.check(self.root)
        self.assertEqual(len(errors), 3, errors)
        for fragment in ("#fake", "#hidden", "#also-fake"):
            self.assertIn(fragment, "\n".join(errors))

    def test_main_tree_urls_require_a_shippable_directory(self):
        repo = "https://github.com/Joycai/sd-dataset-training-tool/tree"
        self.append("README.md", f"[good]({repo}/main/docs) [bad]({repo}/main/missingdir)")
        self.append("README.md", f"[remote]({repo}/other-branch/missingdir)")
        errors = docs.check(self.root)
        self.assertEqual(len(errors), 1, errors)
        self.assertIn("missing path missingdir", errors[0])

    def test_cli_accepts_quoted_paths_and_rejects_bad_types_choices_and_typos(self):
        self.append("README.md", 'python main.py --device-id=1 --allow-video-dir "/tmp/a b" # comment')
        self.append("README.md", "python main.py --force-install-torch cpu")
        self.assertEqual(docs.check(self.root), [])
        for args in (
            "--device-id invalid",
            "--device-id",
            "--host --port 80",
            "--allow-video-dir",
            "--force-install-torch cu999",
            "--dev 1",
            "--portt=22",
            '--host "bad',
        ):
            with self.subTest(args=args):
                self.write("docs/TESTING.md", f"python main.py {args}")
                errors = docs.check(self.root)
                self.assertEqual(len(errors), 1, errors)
                self.assertIn("docs/TESTING.md:1:", errors[0])

    def test_technical_drift_is_caught_with_matching_heading_ids(self):
        self.assertEqual(docs.check(self.root), [])
        for name, old, new in (
            ("Data-Safety-EN", "0.8", "8.0"),
            ("Usage-Guide-EN", "Ctrl+S", "Ctrl+X"),
            ("Getting-Started-EN", "⌘+S", "⌘+X"),
            ("Getting-Started-EN", "127.0.0.1:50051", "127.0.0.1:9999"),
            ("使用详解-CN", "expect_same_tags", "expected_same_tags"),
            ("数据安全与恢复-CN", "FilteredByThreshold: true", "FilteredByThreshold: false"),
            ("Settings-EN", "checked by default", "unchecked by default"),
            ("Data-Safety-EN", "blocked in full", "permitted"),
            ("数据安全与恢复-CN", "清空工作台的标注撤销与重做历史", "保留记录"),
        ):
            with self.subTest(name=name, old=old):
                target = f"wiki/{name}.md"
                initial = (self.root / target).read_text(encoding="utf-8")
                self.assertIn(old, initial)
                self.write(target, initial.replace(old, new, 1))
                self.assertIn(target, "\n".join(docs.check(self.root)))
                self.write(target, initial)
        # Source changes must also invalidate two matching translations.
        self.write("lib/state/editor_session.dart", "autoSaveDelay = Duration(milliseconds: 1200);")
        self.write("lib/state/tag_ops.dart", "defaultMaxHistory = 75;")
        errors = "\n".join(docs.check(self.root))
        for name in ("数据安全与恢复-CN", "Data-Safety-EN"):
            for section in ("saves", "undo"):
                self.assertIn(f"wiki/{name}.md [{section}]", errors)

    def test_api_index_order_method_path_alias_and_request_fields(self):
        name = "AiApiServer/API.md"
        guide = (self.root / name).read_text(encoding="utf-8")
        self.assertEqual(docs.check(self.root), [])
        for old, new in (
            ("/interrogateimage", "/invalid-route"),
            ("POST | `/interrogateimage`", "GET | `/interrogateimage`"),
            ("?name=wd", "?Name=wd"),
            ("/setcustomsustemprompt", "/wrong-alias"),
            ("SerializeVramUsage", "SerializeVRAMUsage"),
            ("AdditionalParameters", "AdditionalParams"),
            ("`FileName`", "`Filename`"),
            ("`DataType`", "`Data_Type`"),
            ("`Model`", "`Models`"),
            ("`Image`", "`image`"),
        ):
            with self.subTest(old=old):
                self.assertIn(old, guide)
                self.write(name, guide.replace(old, new, 1))
                self.assertIn(name, "\n".join(docs.check(self.root)))

        self.write(name, guide)
        path = "AiApiServer/test.http"
        examples = (self.root / path).read_text(encoding="utf-8")
        self.write(path, examples.replace("/interrogateimage", "/misspelled"))
        self.assertIn("method/path order", "\n".join(docs.check(self.root)))

    def test_architecture_table_changes_trigger_flutter_for_push_and_pr(self):
        workflow = (docs.ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
        for event in ("push", "pull_request"):
            with self.subTest(event=event):
                block = re.search(rf"^  {event}:\n((?:    .*\n)+)", workflow, re.MULTILINE)[1]
                self.assertIn("    paths:\n", block)
                filters = re.findall(r"^      - '([^']+)'", block, re.MULTILINE)
                # GitHub evaluates filters in order; the last matching pattern wins.
                matches = [p for p in filters if fnmatchcase("docs/ARCHITECTURE.md", p.lstrip("!"))]
                self.assertTrue(matches and not matches[-1].startswith("!"), matches)
        self.assertIn("run: flutter test", workflow)

    def test_explicit_lan_binding_is_allowed_but_invalid_ports_are_not(self):
        self.append("README.md", "python main.py --host 192.168.1.20 --port 50051")
        self.assertEqual(docs.check(self.root), [])
        self.append("README.md", "默认 0.0.0.0:50051（可以通过 --host 配置）")
        self.append("README.md", "python main.py --port ABC\npython main.py --port=65536")
        errors = docs.check(self.root)
        self.assertEqual(sum("--port" in e and "invalid" in e for e in errors), 2)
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
        config = "AiApiServer/modules/cmd_args.py"
        self.write(config, (self.root / config).read_text().replace("default=50051", "default=60000"))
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
