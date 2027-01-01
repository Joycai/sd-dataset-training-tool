# Dataset Toolkit

[简体中文](README.md) · [English Wiki](wiki/Home-EN.md) · [中文 Wiki](wiki/Home-CN.md) · [Documentation index](docs/README.md)

Dataset Toolkit is a desktop editor for image datasets on Windows, macOS and Linux. Open a local folder to edit matching caption files, organize tags and apply bulk changes. Manual editing works without Python or a model provider.

<div align="center">
  <a href="https://flutter.dev" target="_blank">
    <img src="https://img.shields.io/badge/Framework-Flutter_3.50.3-02569B?logo=flutter" alt="Flutter">
  </a>
  <a href="https://dart.dev" target="_blank">
    <img src="https://img.shields.io/badge/Language-Dart-0175C2?logo=dart" alt="Dart">
  </a>
  <a href="https://www.python.org" target="_blank">
    <img src="https://img.shields.io/badge/AI_Backend-Python_3.12-3776AB?logo=python&logoColor=white" alt="Python">
  </a>
  <a href="./LICENSE" target="_blank">
    <img src="https://img.shields.io/badge/License-GPL_3.0-blue.svg" alt="License">
  </a>
  <br>
  <img src="https://img.shields.io/badge/Platform-Windows-0078D6?logo=windows" alt="Windows">
  <img src="https://img.shields.io/badge/Platform-macOS-000000?logo=apple" alt="macOS">
  <img src="https://img.shields.io/badge/Platform-Linux-FCC624?logo=linux" alt="Linux">
</div>

<!-- section: quick-start -->
## Quick start

1. Download the desktop package for your platform from [Releases](https://github.com/Joycai/sd-dataset-training-tool/releases). macOS requires version 12.0 or later.
2. Click **Open Folder** and choose an image directory. Selecting `image1.png` loads `image1.txt` from the same folder by default.
3. Enter `long hair, blue eyes` in the center panel. Autosave runs 0.8 seconds after the last edit by default. Press `Ctrl+S` (`⌘S` on macOS) to save immediately. Back up the dataset before bulk edits.

[First caption](wiki/Getting-Started-EN.md) · [Usage and shortcuts](wiki/Usage-Guide-EN.md) · [Settings and backups](wiki/Settings-EN.md) · [Data safety and recovery](wiki/Data-Safety-EN.md)

![preview](./.images/preview_en.png)

<!-- section: workbench -->
## Workbench

- **Browse** by subdirectory, filename or nested tag filters. Double-click an image for a separate preview window.
- **Edit** multiple captions per image. Choose the extension and content format separately for WD14 tags, Anima Tag with a trailing sentence, JSON or prose.
- **Organize** tags with dictionary completions, translation and pinyin search, color-coded groups, frequency counts and bulk edits.
- **Review writes** before the assistant changes captions by default. Adding and grouping library tags needs no per-item approval. Deleting library tags or groups asks by default. Library changes stay outside caption undo history. When a merge also rewrites captions, workbench undo covers only the successful caption edits. Image processing uses its own operation IDs for recovery.

<!-- section: optional-ai -->
## Optional AI features

**AiApiServer** handles image tagging, caption generation, foreground masks and translation. Set up an isolated Python 3.12 environment using the [environment guide](docs/ENVIRONMENT_GUIDE.md) (Chinese). The install command below targets NVIDIA CUDA on Windows or Linux. Check the platform-specific dependencies first for CPU or macOS.

```sh
cd AiApiServer
python -m pip install -r requirements.txt
python main.py
```

The server listens on `127.0.0.1:50051` by default. In the caption panel, open **AI tagging parameters → Server URL** and use `http://127.0.0.1:50051` on the same computer. For another device on a trusted private network, bind the server explicitly, for example `python main.py --host 192.168.1.20 --port 50051`. Substitute the server’s actual LAN address and enter the corresponding HTTP URL in the client. The server has no built-in authentication. Keep it off the public internet. See [server setup](AiApiServer/README.md), [API reference](AiApiServer/API.md) and [request examples](AiApiServer/test.http).

The **AI Assistant** connects separately to an LLM provider in Settings. It supports OpenAI-compatible endpoints, Responses, Gemini, Anthropic Messages and local Ollama. Use the floating panel to inspect and convert captions, organize the library, insert prompt presets and preview image operations. Check and re-enter credentials when changing provider origins.

<!-- section: run-from-source -->
## Run from source

Use **Flutter 3.50.3** as pinned in [pubspec.yaml](pubspec.yaml), with its bundled Dart SDK. Replace `windows` with `macos` or `linux` for your platform.

```sh
git clone https://github.com/Joycai/sd-dataset-training-tool.git
cd sd-dataset-training-tool
flutter --version
flutter pub get
flutter gen-l10n
flutter run -d windows
```

[Environment and builds](docs/ENVIRONMENT_GUIDE.md) · [Architecture](docs/ARCHITECTURE.md) · [Repository guide](AGENTS.md) · [Reusable skills](.agents/skills/) · [Codex migration](docs/plans/CODEX_MIGRATION_PLAN.md)

<!-- section: license-and-credits -->
## License and credits

[GNU GPL v3.0](LICENSE). [Joycai](https://github.com/Joycai) contributed the initial idea and development. Gemini (Google) and Claude (Anthropic) assisted with implementation.
