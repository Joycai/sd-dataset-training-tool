"""Offline checks for repository documentation. Run from the repository root."""

import argparse
import json
import posixpath
import re
import runpy
import shlex
import subprocess
from pathlib import Path, PurePosixPath
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
PAIRS = [
    ("README.md", "README.en.md"),
    ("wiki/Home-CN.md", "wiki/Home-EN.md"),
    ("wiki/入门指南-CN.md", "wiki/Getting-Started-EN.md"),
    ("wiki/使用详解-CN.md", "wiki/Usage-Guide-EN.md"),
    ("wiki/设置-CN.md", "wiki/Settings-EN.md"),
    ("wiki/数据安全与恢复-CN.md", "wiki/Data-Safety-EN.md"),
]
INDEX = "docs/plans/README.md"
SETUP = {
    "README.md",
    "README.en.md",
    "AiApiServer/README.md",
    "AiApiServer/API.md",
    "docs/ENVIRONMENT_GUIDE.md",
}


def repository_files(root):
    # Include new documents before staging. Directory links are only valid if
    # the directory contains files that can actually ship with the checkout.
    output = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=root
    )
    return {p for p in output.decode().split("\0") if p and (root / p).is_file()}


def check_command(command, parser):
    """Parse examples with the server's real types and choices, without executing them."""
    try:
        args = shlex.split(command, comments=True)
        # Help normally exits before parsing the remaining options.
        opts, extra = parser.parse_known_args([arg for arg in args if arg not in ("-h", "--help")])
    except (ValueError, argparse.ArgumentError) as exc:
        return f"invalid AiApiServer command: {exc}"
    if extra:
        return f"unexpected AiApiServer arguments: {' '.join(extra)}"
    if not 1 <= opts.port <= 65535:
        return f"invalid --port {opts.port}"


def check_examples(name, text, sdk, parser):
    errors = []
    # Match badges, Markdown emphasis and the SDK cell in the environment table.
    clean = re.sub(r"[*_`|]", " ", text)
    version = r"\bFlutter\s+(?:SDK\s*)?[(（]?v?(\d+\.\d+\.\d+)\b"
    for match in re.finditer(version, clean, re.IGNORECASE):
        if match[1] != sdk:
            errors.append(f"{name}: Flutter {match[1]} differs from pubspec.yaml ({sdk})")
    address = f"{parser.get_default('host')}:{parser.get_default('port')}"
    if name in SETUP and address not in text:
        errors.append(f"{name}: document the CLI default {address}")
    for number, line in enumerate(text.splitlines(), 1):
        if re.search(r"\b(?:defaults?|listens?)\b|默认|监听", line, re.IGNORECASE) and re.search(
            r"\b0\.0\.0\.0:\d+", line
        ):
            errors.append(f"{name}:{number}: wildcard binding is not the default {address}")
        for local in re.findall(r"\b127\.0\.0\.1:\d+", line):
            if local != address and name in SETUP and "--port" not in line:
                errors.append(f"{name}:{number}: {local} differs from CLI default {address}")
        for command in re.findall(r"\bpython3?\s+(?:\S*/)?main\.py\b([^`]*)", line):
            if problem := check_command(command, parser):
                errors.append(f"{name}:{number}: {problem}")
    return errors


def unfenced(text):
    """Keep line numbers while excluding fenced examples."""
    fence = None
    for line in text.splitlines():
        marker = re.match(r"^\s*(`{3,}|~{3,})", line)
        if fence:
            if marker and marker[1].startswith(fence) and not line[marker.end() :].strip():
                fence = None
            yield ""
        elif marker:
            fence = marker[1]
            yield ""
        else:
            yield line


def prose(text):
    for line in unfenced(text):
        yield re.sub(r"`[^`]*`", "code", line)


def outline(name, lines, errors):
    headings = []
    ids = set()
    for i, line in enumerate(lines):
        title = re.match(r"^(#{1,6})\s+", line)
        if not title:
            continue
        depth = len(title[1])
        section = ""
        if depth == 2:
            marker = re.fullmatch(r"<!-- section: ([a-z0-9-]+) -->", lines[i - 1] if i else "")
            if not marker:
                errors.append(f"{name}:{i + 1}: missing section ID")
            elif marker[1] in ids:
                errors.append(f"{name}:{i + 1}: repeated section ID {marker[1]}")
            else:
                section = marker[1]
                ids.add(section)
        headings.append((depth, section))
    if not headings or headings[0][0] != 1:
        errors.append(f"{name}: missing page title")
    return headings


def local_links(name, lines):
    # Inline links and images, reference definitions, and HTML badges.
    for number, line in enumerate(lines, 1):
        destinations = re.findall(r"\]\(\s*(<[^>]+>|[^\s)]+)", line)
        destinations += re.findall(r"^\s{0,3}\[[^]]+\]:\s*(<[^>]+>|\S+)", line)
        destinations += re.findall(r"""\b(?:src|href)=["']([^"']+)["']""", line)
        for raw in destinations:
            url = urlsplit(raw.strip("<>"))
            path = unquote(url.path)
            github = re.fullmatch(r"/Joycai/sd-dataset-training-tool/(?:blob|tree)/main(/.*)?", path)
            if url.netloc == "github.com" and github:
                path = github[1] or "/"
            elif url.scheme or url.netloc:
                continue
            if path.startswith("/"):
                target = posixpath.normpath(path[1:])
            elif path:
                target = posixpath.normpath(posixpath.join(posixpath.dirname(name), path))
            else:
                target = name
            yield number, target, unquote(url.fragment)


def anchors(text):
    # The simple ATX headings and explicit HTML anchors used by these guides.
    text = "\n".join(unfenced(text))
    seen = set(re.findall(r"""<(?:a|h[1-6])\s+(?:id|name)=["']([^"']+)""", text))
    for title in re.findall(r"^#{1,6}[ \t]+(.+)$", text, re.MULTILINE):
        slug = re.sub(r"[^\w -]", "", title.lower()).replace(" ", "-")
        candidate, count = slug, 0
        while candidate in seen:
            count += 1
            candidate = f"{slug}-{count}"
        seen.add(candidate)
    return seen


def guide_facts(root, parser):
    """Pin facts to matching sections. Use (Chinese, English) for localized patterns."""

    def number(file, pattern):
        match = re.search(pattern, (root / "lib/state" / file).read_text(encoding="utf-8"))
        if not match:
            raise ValueError(f"Update the documentation check for {file}: {pattern}")
        return int(match[1])

    delay = number("editor_session.dart", r"autoSaveDelay\s*=\s*Duration\(milliseconds:\s*(\d+)")
    history = number("tag_ops.dart", r"defaultMaxHistory\s*=\s*(\d+)")
    seconds = rf"(?<![\d.]){re.escape(f'{delay / 1000:g}')}\s*(?:秒|seconds?\b)"
    server = re.escape(f"`http://{parser.get_default('host')}:{parser.get_default('port')}`")
    save = [seconds, r"`Ctrl\+S`", r"`⌘\+?S`"]
    shortcuts = ("S", "E", "F", "D", "I", "Z", "Shift+Z", "Y")
    return {
        "README.md": {"quick-start": save, "optional-ai": [server]},
        "wiki/入门指南-CN.md": {"save": save, "optional-ai": [server]},
        "wiki/使用详解-CN.md": {
            "shortcuts": [re.escape(f"`Ctrl+{key}`") for key in shortcuts],
            "caption-editor": [server, r"`Ctrl\+E`"],
            "assistant": [r"`expect_same_tags`", r"`ignore_keys`", r"`train_00001\.png`"],
        },
        "wiki/设置-CN.md": {
            "appearance-captions": [seconds],
            "ai-settings": [server],
            "data-transfer": [
                ("包含 API 密钥默认勾选", "Include API keys is checked by default"),
                ("明文", "plain text"),
            ],
        },
        "wiki/数据安全与恢复-CN.md": {
            "backup": [r"`A\.csv`", r"`a\.log`"],
            "saves": [seconds],
            "undo": [
                rf"\b{history}\s*(?:项历史|operations?\b)",
                ("拒绝整笔回放", "blocked in full"),
                ("清空工作台的标注撤销与重做历史", "clears caption undo and redo history"),
            ],
            "batches": [r"`FilteredByThreshold: true`", ("清空原有标签", "clear tags in overwrite mode")],
        },
    }


def check_pair(cn, en, docs, facts):
    """Compare technical tokens locally so a correct value elsewhere cannot mask a typo."""
    errors = []
    sections = []
    for language, name in enumerate((cn, en)):
        text = "\n".join(unfenced(docs[name]))
        parts = re.split(r"^<!-- section: ([a-z0-9-]+) -->$", text, flags=re.MULTILINE)
        page = dict(zip(parts[1::2], parts[2::2]))
        sections.append(page)
        for section, patterns in facts.get(cn, {}).items():
            for pattern in patterns:
                if isinstance(pattern, tuple):
                    pattern = pattern[language]
                if not re.search(pattern, page.get(section, "")):
                    errors.append(f"{name} [{section}]: expected {pattern}")
    zh, english = sections
    for section in zh.keys() & english.keys():
        tokens = r"`(?:Ctrl\+[^`\n]+|⌘\+?[A-Za-z]+|https?://127\.0\.0\.1:[^`\n]+)`"
        if re.findall(tokens, zh[section]) != re.findall(tokens, english[section]):
            errors.append(f"{cn} / {en} [{section}]: keyboard shortcuts or loopback URLs differ")
    return errors


def request_fields(guide, route, payload):
    """Bind request fields to their endpoint, even when another route uses the same key."""
    local = []
    for line in guide.splitlines():
        if f"`{route}`" in line or f"`POST {route}`" in line:
            local.append(line)
    # The inference flags, model objects and parameter arrays have common definitions.
    shared = {"SkipInternetRequests", "SerializeVramUsage"}
    errors = []

    def visit(data, top_level=False):
        if isinstance(data, dict):
            for key, value in data.items():
                source = "\n".join(local) if top_level and key not in shared else guide
                code = re.findall(r"`([^`\n]+)`", source)
                if not any(re.search(rf"\b{re.escape(key)}\b", span) for span in code):
                    errors.append(f"AiApiServer/API.md: {route} missing request field {key}")
                visit(value)
        elif isinstance(data, list):
            for value in data:
                visit(value)

    visit(payload, top_level=True)
    return errors


def check_api(guide, examples):
    """The Flask contract suite also replays these exact examples against the URL map."""
    errors = []
    guide = "\n".join(unfenced(guide))
    rows = re.findall(r"^\|\s*([A-Z]+)\s*\|\s*`([^`]+)`\s*\|", guide, re.MULTILINE)
    routes = []
    for section in re.split(r"^###.*$", examples, flags=re.MULTILINE):
        request = re.search(r"^([A-Z]+) https?://[^/\s]+(/\S*)$", section, re.MULTILINE)
        if request:
            routes.append(request.groups())
            if request[1] == "POST":
                try:
                    payload = json.loads(section.partition("\n\n")[2])
                    errors.extend(request_fields(guide, request[2], payload))
                except json.JSONDecodeError as exc:
                    errors.append(f"AiApiServer/test.http: malformed JSON for {request[2]}: {exc}")
    if not routes or rows != routes:
        errors.append(f"AiApiServer/API.md: expected test.http method/path order {routes}, found {rows}")
    if "`POST /setcustomsustemprompt`" not in guide:
        errors.append("AiApiServer/API.md: missing legacy alias POST /setcustomsustemprompt")
    return errors


def check(root):
    files = repository_files(root)
    docs = {p: (root / p).read_text(encoding="utf-8") for p in files if p.endswith(".md")}
    paths = files | {str(d) for p in files for d in PurePosixPath(p).parents}
    sdk = re.search(r"^  flutter:\s*(\d+\.\d+\.\d+)\s*$", (root / "pubspec.yaml").read_text(), re.MULTILINE)[
        1
    ]
    build_parser = runpy.run_path(str(root / "AiApiServer/modules/cmd_args.py"))["build_parser"]
    parser = build_parser(add_help=False, allow_abbrev=False, exit_on_error=False)
    errors = []
    links = {}
    required = SETUP | {
        INDEX,
        "docs/README.md",
        "docs/ARCHITECTURE.md",
        "docs/TESTING.md",
        *(p for pair in PAIRS for p in pair),
    }
    for name in sorted(required - docs.keys()):
        errors.append(f"{name}: missing document")
    for name, text in sorted(docs.items()):
        if name == INDEX or not name.startswith("docs/plans/"):
            errors.extend(check_examples(name, text, sdk, parser))
        links[name] = set()
        for line, target, fragment in local_links(name, prose(text)):
            if target not in paths:
                errors.append(f"{name}:{line}: missing path {target}")
            elif fragment and target in docs and fragment not in anchors(docs[target]):
                errors.append(f"{name}:{line}: missing anchor {target}#{fragment}")
            links[name].add(target)
    if "AiApiServer/test.http" not in files:
        errors.append("AiApiServer/test.http: missing HTTP examples")
    elif "AiApiServer/API.md" in docs:
        examples = (root / "AiApiServer/test.http").read_text(encoding="utf-8")
        errors.extend(check_api(docs["AiApiServer/API.md"], examples))
    facts = guide_facts(root, parser)
    for cn, en in PAIRS:
        if cn not in docs or en not in docs:
            continue
        errors.extend(check_pair(cn, en, docs, facts))
        if outline(cn, list(prose(docs[cn])), errors) != outline(en, list(prose(docs[en])), errors):
            errors.append(f"{cn} / {en}: heading levels or section IDs differ")
    for i in range(2):
        readme, home, *pages = [pair[i] for pair in PAIRS]
        for source, expected in [
            (readme, [PAIRS[0][1 - i], home, "docs/README.md"]),
            (home, [PAIRS[1][1 - i], *pages]),
        ]:
            for target in expected:
                if target not in links.get(source, set()):
                    errors.append(f"{source}: missing navigation link to {target}")
    for name in sorted(docs):
        if name.startswith("docs/plans/") and name != INDEX and name not in links.get(INDEX, set()):
            errors.append(f"{INDEX}: unlisted plan {name}")
        if name.startswith("wiki/") and name not in required:
            errors.append(f"{name}: register this wiki pair in PAIRS")
    return errors


if __name__ == "__main__":
    problems = check(ROOT)
    for problem in problems:
        print(problem)
    if problems:
        raise SystemExit(1)
    print("Documentation checks passed.")
