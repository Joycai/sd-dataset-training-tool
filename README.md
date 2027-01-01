# Dataset Toolkit

[English](README.en.md) · [中文 Wiki](wiki/Home-CN.md) · [English Wiki](wiki/Home-EN.md) · [文档索引](docs/README.md)

Dataset Toolkit 是 Windows、macOS 和 Linux 上的图像数据集标注工具。打开本地目录即可编辑图片旁的同名描述文件（caption）、整理标签并批量更新标注。手动标注无需安装 Python 或配置模型。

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
## 快速开始

1. 从 [Releases](https://github.com/Joycai/sd-dataset-training-tool/releases) 下载对应平台的桌面包。macOS 要求 12.0 或更高版本。
2. 点击**打开文件夹**，选择图片目录。单击 `image1.png` 后，编辑器默认读取同目录的 `image1.txt`。
3. 在中栏输入 `long hair, blue eyes`。默认停止输入 0.8 秒后自动保存，也可按 `Ctrl+S`（macOS 用 `⌘S`）立即写入。批量改写前请备份数据集。

[第一次标注](wiki/入门指南-CN.md) · [操作详解与快捷键](wiki/使用详解-CN.md) · [配置与备份](wiki/设置-CN.md) · [数据安全与恢复](wiki/数据安全与恢复-CN.md)

![软件截图](./.images/preview_cn.png)

<!-- section: workbench -->
## 工作台

- **浏览**：按子目录、文件名和嵌套的标签条件筛图，双击图片打开独立预览窗口。
- **编辑**：同一张图可维护多份 caption。支持 WD14 标签、带尾句的 Anima Tag、JSON 和自然语言，文件扩展名与内容格式分别配置。
- **整理**：用词典补全标签、按译文或拼音搜索、整理彩色分组，按出现次数查找并批改数据集标签。
- **控制写入**：助手改写 caption 默认请求确认。添加或归组库内标签无需逐项确认。删除库内标签或分组默认请求确认，标签库变更不进 caption 撤销历史。合并标签并改写标注时，只有成功写入的 caption 可通过工作台撤销。图像处理按独立操作 ID 恢复。

<!-- section: optional-ai -->
## 可选 AI 功能

**AiApiServer** 提供打标、自然语言描述、前景蒙版和翻译。先按[环境指南](docs/ENVIRONMENT_GUIDE.md)配置独立 Python 3.12 环境。以下安装命令适用于 Windows / Linux 的 NVIDIA CUDA 环境。CPU 或 macOS 请先查看平台依赖调整。

```sh
cd AiApiServer
python -m pip install -r requirements.txt
python main.py
```

服务默认仅监听 `127.0.0.1:50051`。在标注面板打开**AI 识别参数 → 服务地址**，同机使用 `http://127.0.0.1:50051`。跨设备访问需在可信私网内显式指定服务器的局域网 IP，例如 `python main.py --host 192.168.1.20 --port 50051`。请换成服务器实际 IP，客户端填写对应的 HTTP 地址。服务未内置鉴权，不要直接暴露到公网。参阅[启动指南](AiApiServer/README.md)、[接口协议](AiApiServer/API.md)和[请求示例](AiApiServer/test.http)。

**AI 助手**独立连接设置里的 LLM 服务商。可用 OpenAI 兼容接口、Responses、Gemini、Anthropic Messages 或本地 Ollama。可在浮动面板中检查和转换 caption、整理标签库、使用提示词预设，或预览图像预处理方案。跨来源更换地址后，请检查并重新填写密钥。

<!-- section: run-from-source -->
## 从源码运行

使用 [pubspec.yaml](pubspec.yaml) 指定的 **Flutter 3.50.3** 和随附的 Dart SDK。按目标平台把下方 `windows` 换成 `macos` 或 `linux`。

```sh
git clone https://github.com/Joycai/sd-dataset-training-tool.git
cd sd-dataset-training-tool
flutter --version
flutter pub get
flutter gen-l10n
flutter run -d windows
```

[环境配置与构建](docs/ENVIRONMENT_GUIDE.md) · [代码架构](docs/ARCHITECTURE.md) · [仓库开发规范](AGENTS.md) · [可复用技能](.agents/skills/) · [Codex 迁移记录](docs/plans/CODEX_MIGRATION_PLAN.md)

<!-- section: license-and-credits -->
## 许可与作者

[GNU GPL v3.0](LICENSE)。[Joycai](https://github.com/Joycai) 提出最初构想并参与开发，Gemini（Google）和 Claude（Anthropic）参与编码与实现。
