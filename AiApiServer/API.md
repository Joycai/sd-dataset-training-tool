# Dataset Toolkit · AiApiServer HTTP API

默认基址为 `http://127.0.0.1:50051`。启动和访问限制见 [README](README.md)。
[可执行请求](test.http) 按下面的顺序排列。先运行前四条检查连接和模型目录，后续请求按需单独执行。
根路径 `/` 没有注册，探活用 `GET /getconfig`。

## 请求索引

| 方法 | 路径 | 输入和返回值 |
|---|---|---|
| GET | `/getconfig` | 返回 `Interrogators`、`Editors`、`Translators` 三组模型 |
| GET | `/listmodelsbytype?name=wd` | 按内部类型精确匹配，返回同样的三组列表。省略 `name` 返回全部 |
| POST | `/getmodelparams` | 传 `{"Name":"SmilingWolf/wd-swinv2-tagger-v3"}`，读取 `Type` 和 `Parameters` |
| GET | `/v1/imageprocessing/capabilities` | 查看前景模型、输出格式及坐标系 |
| POST | `/interrogateimage` | 上传图片或指定服务端视频，按模型返回标签或描述 |
| POST | `/v1/imageprocessing/foreground` | 输出带透明度的 PNG 和前景边界 |
| POST | `/editimage` | 兼容旧客户端的单模型图片编辑 |
| POST | `/translate` | 按语言名称翻译文本 |
| POST | `/setcustomsystemprompt` | 修改当前进程的系统提示词，影响其他客户端 |

## 通用约定

POST 请求使用 `Content-Type: application/json`。字段名区分大小写。
传统接口使用 PascalCase，v1 图像处理接口使用小写及下划线。二进制字段使用标准 Base64 字符串，省略 data URL 前缀。
Flask 限制整个请求体为 128 MiB，Base64 编码会增加体积。过大的请求可能返回 HTTP 413。

请求体无法解析或缺少必填字段时，先检查 HTTP 状态和 `error`。
传统参数查询和推理接口即使返回 HTTP 200，也要检查 `Success`。例如模型不存在或推理失败时，
`Success` 为 `false`，原因见 `ErrorMessage`。目录查询、提示词设置及 v1 不使用这一成功标记。

从模型列表复制完整的 `ModelName`，包括仓库前缀。列表中的 `Category` 用于分组，
`SupportedVideo` 表示视频支持。类型过滤和参数查询使用的是 `wd`、`dd`、`seedx` 等内部类型。

### 传统推理请求

`/interrogateimage`、`/editimage`、`/translate` 均需要两个布尔字段。

- `SkipInternetRequests` 传递给模型加载器，启用前应预备本地模型缓存。它不控制进程启动时的依赖下载，也不提供网络隔离。
- `SerializeVramUsage` 为 `true` 时尝试释放其他模型，仍尊重常驻内存设置。模型运行本身受共享设备锁保护。

单个模型配置包含 `ModelName` 和 `AdditionalParameters`，无额外参数时发送空数组。
每项参数需要 `Key`、`Value`、`Type`、`Comment`。按参数查询结果填写，
例如 `{"Key":"threshold","Value":"0.25","Type":"float1","Comment":""}`。
数值和布尔参数用字符串传值，`list` 传一个选项，`label` 仅作界面说明。

### 图片打标、描述与视频

`/interrogateimage` 使用 `Models` 数组、`FileName`、`DataType` 和 `DataObject`。

- 图片使用 `DataType: 1`，`DataObject` 为完整图片字节的 Base64。
- 视频使用 `DataType: 2`（`VIDEO_PATH`），`DataObject` 为**服务端文件路径**的 UTF-8 字节再做 Base64。
  选用 `SupportedVideo` 为真的模型。默认禁用，启动时需指定 `--allow-video-dir`。
  建议传绝对路径。服务端解析真实路径后要求它是允许目录内已存在的文件。
  客户端本地路径或上传视频字节不能代替服务端文件。

检查 `Result` 中每一项的 `ModelName` 和 `Tags`。标签项含 `Tag` 与 `Probability`。
描述文本也在 `Tag` 中。分数达到阈值（含相等）即保留，服务端不做两位小数舍入。
分数型输出全部低于阈值时，对应项包含 `"FilteredByThreshold": true`。
该字段可缺省。空数组本身不能证明是阈值过滤，桌面端在覆盖已有标签前会校验模型身份和过滤标记。
旧版服务返回的无标记空结果可能因此被拒绝。

### 旧图片编辑与翻译

- `/editimage` 使用单个 `Model`、`Image` 和 `FileName`。
  从响应 `Image` 读取 Base64。
  返回格式可能受文件扩展名影响，JPEG/BMP 会丢失透明通道。需要透明 PNG 时用 v1。
- `/translate` 使用单个 `Model`、`Text`、`FromLang`、`ToLang`。
  响应字段为 `TranslatedText`。
  使用模型参数中 `languages` 列出的名称，例如 `English` 和 `Chinese`。

### 前景处理 v1

能力响应给出 `version`、`foreground_models`、`output_formats`、`coordinate_frame` 和
`named_object_detection`。当前版本为 1，仅支持前景分离和 PNG 输出。

向 `/v1/imageprocessing/foreground` 提交 `version: 1`、`model` 和 `image`。
仅支持单帧、最多 4000 万像素，解码前的原始图片文件不得超过 100 MiB，另受整个请求体限制。
服务端先校正 EXIF 方向，响应包含 `version`、`image`（RGBA PNG）、`mime_type`（`image/png`）、
`width`、`height`、`coordinate_frame`（`exif_normalized_pixels`）和 `foreground_bounds`。
边界按 alpha ≥ 128 计算，顺序为左、上、右、下，右和下为开区间，无前景为 `null`。
输入错误通常返回 HTTP 400，其他处理异常可返回 500。断开连接不保证中止推理。

### 进程级提示词

`POST /setcustomsystemprompt` 接收 `{"Prompt":"Describe only visible details."}`，成功返回 `{}`。
兼容旧拼写 `POST /setcustomsustemprompt`。设置影响使用该提示词的模型（如 JoyCaption、Qwen2.5 和 Keye），
在进程内共享，此接口不写入磁盘。传空字符串清除自定义提示词。共享环境请先协调再修改。

## English quick reference

Run the first four requests in [test.http](test.http) to inspect the service without loading weights.
Use the exact model IDs from `GET /getconfig`. Check HTTP status first, then `Success` and
`ErrorMessage` for legacy inference and parameter requests. The final example changes the
process-wide prompt. The v1 foreground response contains an EXIF-normalized RGBA PNG.
`VIDEO_PATH` requires an explicitly allowed server directory and a video-capable model.

参照 [路由](main.py)、[请求类型](modules/server_dataclasses.py)、[参数处理](modules/model_parameters.py)
与 [v1 图像处理](modules/image_processing.py)。[HTTP 契约测试](tests/test_http_contract.py) 会读取并执行示例。
