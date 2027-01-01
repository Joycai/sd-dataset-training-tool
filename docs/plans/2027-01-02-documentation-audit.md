# 文档审计 / Documentation audit

基线 / Baseline `09dda92` · 2027-01-02

## 范围 / Scope

| 编号 / ID | 修订 / Change | 核对依据 / Evidence |
| --- | --- | --- |
| DOC-01 | 默认监听与局域网 / Binding and LAN access | [CLI](../../AiApiServer/modules/cmd_args.py) |
| DOC-02 | 可运行的完整模型名及样例 / Model IDs and examples | [HTTP tests](../../AiApiServer/tests/test_http_contract.py) |
| DOC-03 | 标注、库和词典确认与撤销 / Approval and undo | [Tool permissions](../../test/agent/write_guard_metadata_test.dart) · [History](../../lib/state/tag_ops.dart) |
| DOC-04 | 跨来源密钥隔离 / Credential origins | [Imports](../../test/state/data_transfer_test.dart) · [Editor](../../test/views/dialogs/llm_profile_dialog_test.dart) |
| DOC-05 | 重置前保存并关闭目录 / Reset and save | [Workbench](../../test/widget_test.dart) |
| DOC-06 | 批量目标与冲突保护 / Batch safety | [Shared captions](../../test/state/caption_write_safety_test.dart) · [Empty responses](../../test/state/empty_prediction_test.dart) |
| DOC-07 | 会话额度与上下文压缩 / Session cap and compaction | [Budget](../../test/agent/context_budget_test.dart) · [Session](../../lib/agent/agent_session.dart) |
| DOC-08 | 后端测试指引 / Backend test commands | [Server workflow](../../.github/workflows/server.yml) |
| DOC-09 | HTTP 接口约定 / API contract | [Routes](../../AiApiServer/main.py) · [Types](../../AiApiServer/modules/server_dataclasses.py) |
| DOC-10 | 精简双语首页 / Project overview | [中文](../../README.md) · [English](../../README.en.md) |
| DOC-11 | 保留旧计划及 Git 证据 / Historical records | [Index](README.md) |
| DOC-12 | 双语导航 / Wiki navigation | [中文](../../wiki/Home-CN.md) · [English](../../wiki/Home-EN.md) |
| DOC-13 | 产品名与包名区分 / Display and package names | [Manifest](../../pubspec.yaml) |
| DOC-14 | 状态所有权和数据流 / Ownership and data flow | [Architecture](../ARCHITECTURE.md) · [Layer tests](../../test/tool/check_layers_test.dart) |
| DOC-15 | 离线检查和文档 CI / Offline checks and CI | [Negative tests](../../test/tool/test_check_docs.py) · [Workflow](../../.github/workflows/docs.yml) |

## 验收 / Validation

按[测试指南](../TESTING.md)运行文档负例、仓库检查、HTTP 样例和受影响的应用与后端检查。保留原有 19 份历史记录，核对索引证据和本地化状态。

Run the [documented checks](../TESTING.md), including negative cases and HTTP examples. Verify the history index, application and backend checks, and localization status without rewriting the 19 earlier records.

## 设置提示复核 / Settings text follow-up

初次审计发现三处设置说明与实际边界不一致。后续范围包括中英文提示、本地化再生成和窄窗口回归测试，保留原有应用行为。

The initial audit identified three ambiguous settings descriptions. The follow-up covers both languages, regenerated localizations and narrow-window regression tests without changing application behavior.

- `agentConfirmWritesDesc` 原来泛称所有改动均能撤销。区分标注写入、删除库内标签或分组、图像操作的确认范围和标注历史边界。
  Clarify which actions request confirmation. Caption undo excludes tag-library and dictionary changes.
- `agentTokenCapDesc` 原来声称始终重发完整历史。说明会话累计额度、下次会话生效、长上下文压缩与最近四张图片的上限。
  Distinguish the cumulative cap for the next session from history compaction and the four-image limit.
- `dataImportDesc` 原来笼统承诺不删除本地内容。说明同名供应商跨来源覆盖时原地址的密钥不随新地址迁移。
  A cross-origin overwrite does not carry the local credential to a different provider address.

核对 / Verify [中文](../../lib/l10n/app_zh.arb) · [English](../../lib/l10n/app_en.arb) · [设置测试 / Settings tests](../../test/views/dialogs/settings_dialog_test.dart) · [导入测试 / Import tests](../../test/views/dialogs/data_transfer_dialog_test.dart)

## 初次审计结果 / Initial audit results

| 检查 / Check | 结果 / Result |
| --- | --- |
| 文档检查 / Documentation | 9 项通过。旧版监听地址和 SDK 版本均能触发错误。 / 9 passed. Baseline binding and SDK errors were detected. |
| 索引 / Index | 19 份旧文件逐字节一致，核对了提交记录。 / All 19 previous records are byte-identical to the baseline. Commit references verified. |
| 工作流 / Workflows | `actionlint` 1.7.12 通过。 / Both affected workflows passed. |
| Python 3.11.16 | 编译、Ruff、模型元数据和 29 项测试通过，含 8 项 HTTP 测试。 / Compilation, lint, metadata and 29 tests passed, including 8 HTTP tests. |
| Flutter 3.50.3 / Dart 3.14.3 | 依赖、本地化、格式、分析和分层通过。1,170 项通过，1 项因文件系统跳过。 / Dependencies, localization, formatting, analysis and layers passed. 1,170 tests passed with one filesystem-dependent skip. |

接口样例和本地客户端联调用模拟推理。未下载真实权重，未验证 GPU、外部链接可用性或各平台构建。

Examples and the local client smoke test used simulated inference. Live weights, GPUs, external link availability and platform builds were outside this check.

## 后续验收 / Follow-up validation

中英文提示已更新。核对会话放行例外、长对话压缩和不同来源的密钥处理。新增的设置及导入界面测试在 800 × 600 窗口检查提示可见性和跨来源覆盖后的密钥状态。

The revised descriptions cover session-wide approval, context compaction and credentials scoped to provider origins. Widget tests check both languages at 800 × 600, including key removal after an overwrite across origins.

| 本地检查 / Local checks | 结果 / Results |
| --- | --- |
| 本地化 / Localization | 每种语言各改 3 个值。两份 ARB 和三份生成文件再次生成无漂移。 / Three values changed per language. Regeneration matched the two ARBs and three generated files. |
| Flutter 3.50.3 / Dart 3.14.3 | 依赖、256 文件格式检查、分析和分层通过。1,178 项通过，新增 8 项，1 项因文件系统跳过。 / Dependencies, formatting, analysis and layers passed. 1,178 tests passed including 8 new cases, with one filesystem-dependent skip. |
| Python 3.11.16 | 编译、Ruff、模型元数据和 29 项测试通过。 / Compilation, Ruff, metadata and 29 tests passed. |
| 文档与工作流 / Docs and workflows | 9 项文档测试、仓库检查、8 项 HTTP 契约测试和 actionlint 通过。 / All 9 documentation tests, repository checks, 8 HTTP contract tests and actionlint passed. |
