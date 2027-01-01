"""Offline checks for repository documentation. Run from the repository root."""

import ast
import posixpath
import re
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


def server_options(source):
    """Read literal argparse options without starting the server or importing torch."""
    options = {}
    for node in ast.walk(ast.parse(source)):
        if isinstance(node, ast.Call) and getattr(node.func, "attr", "") == "add_argument":
            default = next((ast.literal_eval(k.value) for k in node.keywords if k.arg == "default"), None)
            for arg in node.args:
                options[ast.literal_eval(arg)] = default
    return options


def check_examples(name, text, sdk, options):
    errors = []
    # Match badges, Markdown emphasis and the SDK cell in the environment table.
    clean = re.sub(r"[*_`|]", " ", text)
    version = r"\bFlutter\s+(?:SDK\s*)?[(（]?v?(\d+\.\d+\.\d+)\b"
    for match in re.finditer(version, clean, re.IGNORECASE):
        if match[1] != sdk:
            errors.append(f"{name}: Flutter {match[1]} differs from pubspec.yaml ({sdk})")
    address = f"{options['--host']}:{options['--port']}"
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
        for command in re.findall(r"\bpython3?\s+(?:\S*/)?main\.py\b([^`#]*)", line):
            for flag in re.findall(r"(?<!\S)--[\w-]+", command):
                if flag not in options and flag != "--help":
                    errors.append(f"{name}:{number}: unknown AiApiServer option {flag}")
            for port in re.findall(r"(?<!\S)--port(?:=|\s+|$)(\S*)", command):
                if not port.isdecimal() or not 1 <= int(port) <= 65535:
                    errors.append(f"{name}:{number}: invalid --port {port!r}")
    return errors


def prose(text):
    """Keep line numbers while excluding fenced examples and inline code."""
    fence = None
    for line in text.splitlines():
        marker = re.match(r"^\s*(`{3,}|~{3,})", line)
        if fence:
            if marker and marker[1].startswith(fence):
                fence = None
            yield ""
        elif marker:
            fence = marker[1]
            yield ""
        else:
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
            if url.netloc == "github.com" and path.startswith("/Joycai/sd-dataset-training-tool/blob/main/"):
                path = "/" + path.split("/blob/main/", 1)[1]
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
    seen = set(re.findall(r"""<(?:a|h[1-6])\s+(?:id|name)=["']([^"']+)""", text))
    for title in re.findall(r"^#{1,6}\s+(.+)$", text, re.MULTILINE):
        slug = re.sub(r"[^\w -]", "", title.lower()).replace(" ", "-")
        candidate, count = slug, 0
        while candidate in seen:
            count += 1
            candidate = f"{slug}-{count}"
        seen.add(candidate)
    return seen


def check(root):
    files = repository_files(root)
    docs = {p: (root / p).read_text(encoding="utf-8") for p in files if p.endswith(".md")}
    paths = files | {str(d) for p in files for d in PurePosixPath(p).parents}
    sdk = re.search(r"^  flutter:\s*(\d+\.\d+\.\d+)\s*$", (root / "pubspec.yaml").read_text(), re.MULTILINE)[
        1
    ]
    options = server_options((root / "AiApiServer/modules/cmd_args.py").read_text())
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
            errors.extend(check_examples(name, text, sdk, options))
        links[name] = set()
        for line, target, fragment in local_links(name, prose(text)):
            if target not in paths:
                errors.append(f"{name}:{line}: missing path {target}")
            elif fragment and target in docs and fragment not in anchors(docs[target]):
                errors.append(f"{name}:{line}: missing anchor {target}#{fragment}")
            links[name].add(target)
    for cn, en in PAIRS:
        if cn not in docs or en not in docs:
            continue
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
