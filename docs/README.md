# Dataset Toolkit 开发指南 / Developer guide

[中文首页](../README.md) · [English overview](../README.en.md) · [中文 Wiki](../wiki/Home-CN.md) · [English wiki](../wiki/Home-EN.md)

## 从任务入手 / Start with a task

| 目标 / Goal | 入口 / Reference |
| --- | --- |
| 安装工具、构建应用 / Install tools and build | [环境与构建指南 / Setup](ENVIRONMENT_GUIDE.md) · [SDK 与依赖 / SDK and dependencies](../pubspec.yaml) |
| 理解代码与数据流 / Trace the code and data flows | [架构与状态所有权 / Architecture and ownership](ARCHITECTURE.md) |
| 写测试、复现 CI / Write tests and reproduce CI | [测试指南 / Testing](TESTING.md) · [提交检查 / Repository instructions](../AGENTS.md) |
| 运行可选的 Python 服务 / Run the optional Python service | [后端说明 / Server setup](../AiApiServer/README.md) · [接口契约 / API](../AiApiServer/API.md) · [请求样例 / Examples](../AiApiServer/test.http) |
| 处理误写和恢复 / Handle write conflicts and recovery | [数据安全与恢复](../wiki/数据安全与恢复-CN.md) · [Data safety and recovery](../wiki/Data-Safety-EN.md) |
| 查设计背景 / Find design decisions | [计划状态与替代文档 / Plan status and current guidance](plans/README.md) |

## 提交前 / Before opening a pull request

从仓库根目录运行检查。使用 `pubspec.yaml` 锁定的 Flutter 及其自带 Dart。只编辑字幕无需启动 Python 服务。修改依赖边界时同步检查架构表、检查器和测试。修改接口时同步检查客户端、后端、样例与契约测试。

Run checks from the repository root using the exact Flutter SDK in `pubspec.yaml` and its bundled Dart. Caption editing works without the Python server. Keep the architecture table, checker and tests together when changing dependencies between layers. For API changes, check the client, server, examples and contract tests together.

- [应用检查 / App CI](../.github/workflows/ci.yml) · [后端检查 / Server CI](../.github/workflows/server.yml) · [文档检查 / Docs CI](../.github/workflows/docs.yml)
- [PR 模板 / PR template](../.github/PULL_REQUEST_TEMPLATE.md) · [手动发布流程 / Manual release workflow](../.github/workflows/release.yml)
