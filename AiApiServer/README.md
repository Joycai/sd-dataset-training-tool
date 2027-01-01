# Dataset Toolkit · AiApiServer

可选的 Flask 服务，提供图片打标、自然语言描述、去背景和翻译。
手工编辑数据集无需启动服务。独立源码包可直接从下方安装，完整仓库另有
[平台环境指南](https://github.com/Joycai/sd-dataset-training-tool/blob/main/docs/ENVIRONMENT_GUIDE.md) 和 [桌面端 HTTP 客户端](https://github.com/Joycai/sd-dataset-training-tool/blob/main/lib/services/ai_tagger_service.dart)。

## 安装与启动

从仓库根目录或解压后的源码包根目录开始。下面以 Windows / Linux 的 NVIDIA 环境为例。
推理环境推荐 Python 3.12。CPU、macOS 和 libvips 配置见下方。

```bash
cd AiApiServer
conda create -n bdtm python=3.12
conda activate bdtm
python -m pip install -r requirements.txt
python main.py
```

默认仅监听本机 `127.0.0.1:50051`。在桌面端字幕面板点击调节图标，进入 **AI 识别参数 → 服务地址**，
填入 `http://127.0.0.1:50051`，按回车或点击 **刷新模型列表**。

另开终端检查服务，成功时应看到 `Interrogators`、`Editors`、`Translators`。

```bash
curl http://127.0.0.1:50051/getconfig
```

[接口说明](API.md) 和 [可执行请求](test.http) 随源码包提供。前四条只查元数据。
后续推理可能下载权重并占用显存，末条请求会更改进程共享的提示词，请按需逐条执行。

完整仓库还可在根目录执行 `dart run tool/ai_tagger_smoke.dart`，或追加图片路径。
脚本固定访问本机默认端口，默认图片是 `assets/icon/icon.png`，会实际调用名称包含
`wd-swinv2-tagger-v3` 的模型。请检查控制台是否打印第 4 步及标签结果，提前退出不代表推理成功。

## 访问范围与设备

以下命令在 `AiApiServer` 目录中按需选用，每次只启动一个服务。

```bash
python main.py --host 192.168.1.20 --port 50051
python main.py --device-id 1
python main.py --allow-video-dir /srv/dataset-videos
```

- 局域网示例须把 IP 换成本机实际网卡地址，客户端填相同的可达地址和端口。
  `--host 0.0.0.0` 会监听所有 IPv4 接口，客户端不能用它作为目标地址。
  服务未内置身份验证或 TLS，日志可能包含文件名和翻译文本。仅向可信设备开放，用防火墙限制来源，避免直接暴露到公网。
- `--device-id` 用于设备选择代码中的 CUDA 编号。WD 使用独立的 ONNX Runtime provider 配置，
  请单独检查其实际设备。PyTorch 的设备选择见 [devices.py](modules/devices.py)。
- 视频路径默认关闭。只为需要的文件授权专用目录。能访问服务的客户端可请求处理该目录内的服务端文件。

## 平台注意事项

- [requirements.txt](requirements.txt) 使用 cu126 附加源和 `onnxruntime-gpu`。检查安装后实际解析的
  PyTorch、CUDA 和 ONNX Runtime 版本。CUDA provider 加载失败时，WD 可能回退到 CPU。
- CPU 方案可另存一份依赖文件，将 `onnxruntime-gpu` 换为 `onnxruntime`，移除 cu126 源和
  `torch`、`torchvision`、`torchaudio` 三行。先安装平台适用的 PyTorch，再安装修改后的依赖。
  macOS 的部分视频或量化依赖可能缺少对应安装包。请先验证所选模型可用。
- Windows 下 [Moondream 初始化](modules/interrogators/moondream2_captioning.py) 会调用
  [DLL 加载器](modules/pyvips_dll_handler.py)，在需要时下载 libvips 到工作目录的 `vips-dev-8.16/`。
  Linux 和 macOS 按系统安装 libvips。部分模型允许加载远程仓库代码，请使用可信来源。

## 后端回归测试

在完整仓库根目录使用独立的 Python 3.11 环境运行 [后端 CI](https://github.com/Joycai/sd-dataset-training-tool/blob/main/.github/workflows/server.yml)
的检查。测试依赖统一维护在 [requirements-test.txt](requirements-test.txt)。

```bash
python -m pip install -r AiApiServer/requirements-test.txt
python -m compileall -q AiApiServer
pipx run ruff check AiApiServer
python -m unittest discover -s AiApiServer/tests -p 'test_*.py'
```

只检查 HTTP 示例和协议时可运行 `python -m unittest discover -s AiApiServer/tests -p test_http_contract.py`。
测试使用真实 Flask 路由和 JSON 编解码，模拟模型推理，无需 GPU 或下载权重。
额外的本地模型元数据检查见 [AGENTS.md](AGENTS.md)。

## English quick start

Use an isolated Python 3.12 environment for inference. From `AiApiServer/`, install
`requirements.txt` and run `python main.py`. The default is `127.0.0.1:50051`.
Open **AI tagging parameters → Server URL** in the caption panel and refresh the models.
Check `GET /getconfig` first. See [API.md](API.md) and [test.http](test.http) for requests.
To allow LAN clients, bind a trusted interface with `--host` and `--port` and restrict access.
The server has no built-in authentication or TLS. Video paths require `--allow-video-dir`.
