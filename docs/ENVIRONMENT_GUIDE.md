# 环境配置与构建指南

本指南覆盖本项目两个组成部分的环境配置：

1. **Flutter 桌面客户端**（仓库根目录）— 主程序，Windows / macOS / Linux 三平台。
2. **AiApiServer**（[`AiApiServer/`](../AiApiServer/) 子目录）— 可选的 Python AI 后端，
   为客户端提供 AI 打标、自然语言描述、去背景和翻译能力。手动编辑和本地图像处理无需此服务；AI 助手对话直接连接配置的 LLM 服务商，也不依赖此服务（调用打标或去背景工具时除外）。

---

## 一、Flutter 桌面客户端

### 1.1 通用要求

| 项目 | 要求 |
|------|------|
| Flutter SDK | **3.50.3（精确版本）**（使用其自带的 Dart SDK；项目语言约束为 `>=3.9.0 <4.0.0`，见 [pubspec.yaml](../pubspec.yaml)） |
| 渠道 | stable |

CI 与发布工作流都从 `pubspec.yaml` 读取 Flutter 精确版本。本地版本不匹配时请切换 SDK，不要通过升级依赖绕过。

获取依赖并生成本地化：

```bash
flutter --version
flutter pub get
flutter gen-l10n
```

开发调试直接运行：

```bash
flutter run -d windows   # 或 macos / linux
```

### 1.2 Windows

**环境要求**

- Windows 10 及以上
- Visual Studio 2022（或更高），勾选 **“使用 C++ 的桌面开发”** 工作负载
- 可用 `flutter doctor` 确认 `Visual Studio - develop Windows apps` 打勾

**打包构建**

```bash
flutter build windows --release
```

产物目录：`build\windows\x64\runner\Release\`（整个目录即绿色版程序，
`dataset_training_tool.exe` 与同目录 DLL、`data\` 需一起分发）。

### 1.3 macOS

**环境要求**

- 应用部署目标为 **macOS 12.0 及以上**。
- 安装与所用 Flutter SDK 兼容的 Xcode 及命令行工具（`xcode-select --install`），用 `flutter doctor -v` 检查本机配置。
- 本项目已**移除 CocoaPods**，原生依赖（`desktop_multi_window` 等）全部通过
  **Swift Package Manager** 管理，无需安装 Ruby / CocoaPods，首次构建时 Xcode
  会自动解析 Swift 包。

**打包构建**

```bash
flutter build macos --release
```

产物：`build/macos/Build/Products/Release/Dataset Toolkit.app`。
如需分发给他人，还需自行完成签名与公证（codesign / notarytool）。

### 1.4 Linux

**环境要求**（以 Debian / Ubuntu 为例）：

```bash
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev
```

**打包构建**

```bash
flutter build linux --release
```

产物目录：`build/linux/x64/release/bundle/`（整个 `bundle` 目录一起分发）。

### 1.5 提交前校验与发布

在仓库根目录运行与 CI 相同的检查（使用上述 Flutter SDK 的 `dart`）：

```bash
flutter pub get
flutter gen-l10n
git status --porcelain lib/l10n
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
dart run tool/check_layers.dart
flutter test
```

本地化状态检查应为空；如有预期生成变更，审查并一并提交。目录分层与文件 I/O 边界见[代码架构](ARCHITECTURE.md)。文档修改按[测试指南](TESTING.md)检查链接、版本与 HTTP 示例。影响应用行为或构建检查的改动还须运行相应的完整检查。

[Release 工作流](../.github/workflows/release.yml)在手动触发后先复用 CI 检查，再构建 Windows x64 ZIP、macOS universal ZIP、Linux x64 tar.gz 和 AI 服务源码 ZIP。`dry_run` 只上传构建产物，不创建标签或发布；正式发布由工作流读取 `pubspec.yaml` 版本并创建标签。macOS 产物未签名，需自行签名与公证以正式分发。

---

## 二、AiApiServer Python 环境

AiApiServer 是 Dataset Toolkit 的可选 Flask 后端，默认仅监听本机 `127.0.0.1:50051`。
桌面端从字幕面板的调节图标进入 **AI 识别参数 → 服务地址**，默认值为
`http://127.0.0.1:50051`。输入地址后按回车或点击 **刷新模型列表**。

### 2.1 Python 版本与虚拟环境

- **推荐 Python 3.12**
- 强烈建议使用独立虚拟环境（conda 或 venv），避免污染系统环境：

```bash
# conda（推荐）
conda create -n bdtm python=3.12
conda activate bdtm
```

```bash
# 或 venv
python3.12 -m venv .venv
# Windows: .venv\Scripts\activate    Linux/macOS: source .venv/bin/activate
```

### 2.2 平台 × 硬件安装矩阵

[requirements.txt](../AiApiServer/requirements.txt) 默认面向 **Windows / Linux + NVIDIA GPU（CUDA 12.6）**。
其它组合按下表调整：

| 平台 | 硬件 | onnxruntime | torch 来源 | 推理设备 |
|------|------|-------------|-----------|----------|
| Windows / Linux | NVIDIA GPU | `onnxruntime-gpu` | `whl/cu126` 源 | CUDA |
| Windows / Linux | 无 N 卡（CPU / AMD / 核显） | `onnxruntime` | `whl/cpu` 源 | CPU |
| macOS（Intel / Apple Silicon） | — | `onnxruntime` | PyPI 默认 | torch 模型走 MPS，ONNX 模型走 CPU |

> PyTorch 的设备选择按 **CUDA → MPS → DirectML → CPU** 的顺序
> 探测（见 [modules/devices.py](../AiApiServer/modules/devices.py)），WD 使用独立的 ONNX Runtime provider 配置。

### 2.3 GPU 安装（Windows / Linux + NVIDIA）

先确认驱动可用，例如用 `nvidia-smi` 检查设备。从仓库根目录运行以下命令。

```bash
cd AiApiServer
python -m pip install -r requirements.txt
```

依赖文件提供 cu126 附加源，但没有固定所有包的版本。请核对实际安装的 PyTorch、CUDA、
cuDNN 与 ONNX Runtime GPU 包是否兼容。WD 使用 ONNX Runtime，CUDA provider 加载失败时
可能回退到 CPU。遇到缺少 CUDA 动态库的报错，请先检查运行环境和依赖版本。

### 2.4 CPU 替代方案（无可用 GPU 时）

在 `AiApiServer/` 中准备单独的 CPU 依赖列表，保留原始依赖文件。

1. 复制一份 `requirements.txt` 为 `requirements-cpu.txt`，做两处修改：
   - `onnxruntime-gpu>=1.18.1` 改为 `onnxruntime>=1.18.1`
   - 删除末尾的 `--extra-index-url https://download.pytorch.org/whl/cu126`
     以及 `torch`、`torchvision`、`torchaudio` 四行
2. 先装 CPU 版 torch，再装其余依赖：

```bash
python -m pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cpu
python -m pip install -r requirements-cpu.txt
```

CPU 推理可先尝试 WD 系列打标。大型多模态模型的算力和内存需求较高，
部分量化或视频依赖可能限制平台选择。

### 2.5 macOS 安装

macOS 无 CUDA，安装方式与 CPU 方案类似，但 torch 直接用 PyPI 默认版
（可用时使用 MPS）。

1. 同 2.4 制作 `requirements-cpu.txt`（`onnxruntime-gpu` → `onnxruntime`，
   删除 cu126 源及 torch 三行）
2. 安装：

```bash
python -m pip install torch torchvision torchaudio
python -m pip install -r requirements-cpu.txt
```

macOS 下 WD 的 ONNX 推理使用 CPU。检查 `bitsandbytes`、`decord` 等依赖是否提供匹配平台的包。
部分模块在启动时即导入依赖，调整列表后须重新验证启动和目标模型。

### 2.6 libvips 原生依赖

使用 `pyvips` 时需要底层 **libvips** 动态库。Windows 的 [DLL 加载器](../AiApiServer/modules/pyvips_dll_handler.py) 由 Moondream 初始化流程调用。

| 平台 | 做法 |
|------|------|
| Windows | 初始化 Moondream 时，若本地目录不存在或为空，自动从 [libvips 官方发行包](https://github.com/libvips/build-win64-mxe/releases/tag/v8.16.0) 下载并解压到工作目录的 `vips-dev-8.16/` |
| Linux | `sudo apt install libvips`（部分发行版包名为 `libvips42` 或 `libvips-dev`） |
| macOS | `brew install vips` |

### 2.7 启动与验证

在已安装推理依赖的环境中，从仓库根目录进入服务目录。已在该目录时直接运行第二行。

```bash
cd AiApiServer
python main.py
```

默认仅监听 `127.0.0.1:50051`。在另一终端运行 `curl http://127.0.0.1:50051/getconfig`。
成功时返回三组模型信息，根路径 `/` 没有注册。以下为独立的启动示例。

```bash
python main.py --host 192.168.1.20 --port 50051
python main.py --device-id 1
python main.py --allow-video-dir /srv/dataset-videos
```

- 局域网访问须显式选择服务器实际拥有的 IP。将示例地址替换为该地址，客户端填
  `http://192.168.1.20:50051` 中对应的 IP 和端口。`--host 0.0.0.0` 会监听所有 IPv4 接口，
  客户端须使用可达的服务器地址。服务没有内置身份验证或 TLS，只向可信设备开放，用防火墙限制来源。
- 多卡环境中 `--device-id 1` 选择 CUDA 编号 1，WD 的 ONNX Runtime 设备需单独核实。
- 视频路径请求默认关闭。`--allow-video-dir` 仅应指向专用目录。服务端校验解析后的文件路径，
  可访问服务的客户端能请求处理该目录中的视频。
- 首次推理可能下载权重并执行模型仓库代码，请使用可信来源。参阅 [接口说明](../AiApiServer/API.md)
  和 [可执行请求](../AiApiServer/test.http) 时，先单独运行前四条元数据请求。
- 完整仓库的 Dart 冒烟脚本固定使用本机默认端口，从仓库根目录运行
  `dart run tool/ai_tagger_smoke.dart`，可追加图片路径。默认读取 `assets/icon/icon.png`，
  查询 `wd-swinv2-tagger-v3` 模型及参数后实际打标。应看到第四步及标签结果。
  不需要真实推理的验证方式见 [后端测试说明](../AiApiServer/README.md)。

### 2.8 常见问题

| 现象 | 检查方法 |
|------|----------|
| WD 打标变慢 | 检查 ONNX Runtime 是否使用 CPU，核对 GPU 运行库，见 2.3 |
| 启动报 pyvips / vips 相关错误 | 检查 libvips 和 Windows 的 `vips-dev-8.16/bin`，见 2.6 |
| 模型下载失败 | 检查网络、仓库访问权限及缓存目录的写入权限 |
| 客户端无法连接 | 先在服务端访问 `/getconfig`，再检查客户端服务地址、监听网卡和防火墙。默认回环监听不接受其他机器的请求 |
