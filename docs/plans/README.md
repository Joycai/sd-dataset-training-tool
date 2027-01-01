# 计划与验收记录 / Plans and validation records

[开发入口 / Developer guide](../README.md) · [架构 / Architecture](../ARCHITECTURE.md) · [测试 / Testing](../TESTING.md)

日期取自计划或首次提交。状态只描述该次交付。旧版 SDK、路径、未勾选项和测试数留在原文，维护时先看末列的现行资料。用 `git log --follow -- docs/plans/<file>` 核对移动前的提交。

Dates refer to the plan or first commit. Status describes the recorded work. Historical SDK versions, paths, checklists and counts remain intact. Consult the final column for current guidance. Use Git history with `--follow` to trace renamed documents.

## 本轮 / Current work

| 日期 / Date | 记录 / Record | 状态 / Status | 基线 / Base | 现行资料 / Current |
| --- | --- | --- | --- | --- |
| 2027-01-02 | [文档复核与数据保护 / Documentation follow-up](2027-01-02-documentation-followup.md) | 已实现并通过针对性验证 / Focused checks passed | `bf01cb6` | [测试 / Testing](../TESTING.md) |

## 历史 / History

| 日期 / Date | 记录 / Record | 状态 / Status | 证据 / Evidence | 现行资料 / Current |
| --- | --- | --- | --- | --- |
| 2027-01-02 | [文档审计与设置提示 / Documentation and settings text](2027-01-02-documentation-audit.md) | 已合入 / Merged | [#143](https://github.com/Joycai/sd-dataset-training-tool/pull/143) | [文档 / Docs](../README.md) |
| 2027-01-01 | [异步测试 / Async tests](2027-01-01-async-test-stability.md) | 已合入 / Merged | [#142](https://github.com/Joycai/sd-dataset-training-tool/pull/142) | [测试 / Testing](../TESTING.md) |
| 2027-01-01 | [合并前修复 / Pre-merge fixes](2027-01-01-premerge-fixes.md) | 已合入 / Merged | [#141][pr141] | [数据安全 / Safety](../../wiki/Data-Safety-EN.md) |
| 2027-01-01 | [最终复核 / Final review](2027-01-01-final-review-fixes.md) | 已合入 / Merged | [#141][pr141] | [接口 / API](../../AiApiServer/API.md) |
| 2027-01-01 | [回退与 HTTP / Regressions](2027-01-01-review-regressions.md) | 已合入 / Merged | [#141][pr141] | [测试 / Testing](../TESTING.md) |
| 2027-01-01 | [模块拆分 / Module split](2027-01-01-module-refactor.md) | 已合入 / Merged | [#141][pr141] | [架构 / Architecture](../ARCHITECTURE.md) |
| 2027-01-01 | [八项 P2 / Eight P2 fixes](2027-01-01-eight-p2-fixes.md) | 已合入 / Merged | [#141][pr141] | [安全 / Safety](../../wiki/数据安全与恢复-CN.md) |
| 2027-01-01 | [五项 P1 / Five P1 fixes](2027-01-01-five-p1-fixes.md) | 已合入 / Merged | [#141][pr141] | [架构 / Architecture](../ARCHITECTURE.md) |
| 2026-11-29 | [Material UI 迁移 / Migration](2026-11-29-flutter-3-50-material-ui.md) | 已迁移 / Migrated | `6577041` | [SDK](../../pubspec.yaml) |
| 2026-10-27 | [文档同步 / Documentation refresh](2026-10-27-documentation-refresh.md) | 已更新 / Superseded | `a5ac87c` | [开发入口 / Docs](../README.md) |
| 2026-10-24 | [推理协议审计 / LLM audit](2026-10-24-llm-effort-audit.md) | 已合入 / Merged | `fb1e519`, `a70287e` | [协议实现 / Clients](../../lib/services/llm/) |
| 2026-10-24 | [依赖刷新 / Dependency refresh](2026-10-24-dependency-refresh.md) | 已更新 / Superseded | `fb6eae4` | [依赖 / Dependencies](../../pubspec.yaml) |
| 2026-10-05 | [图像预处理 / Image preprocessing](AGENT_IMAGE_PREPROCESSING_PLAN.md) | 初版实现 / Initial implementation | `f86b7a4` | [恢复 / Recovery](../../wiki/数据安全与恢复-CN.md) |
| 2026-10-02 | [Codex 迁移 / Migration](CODEX_MIGRATION_PLAN.md) | 已迁移 / Migrated | `b41c194` | [仓库约定 / Instructions](../../AGENTS.md) |
| 2026-09-26 | [CI 优化 / CI optimization](CI_OPTIMIZATION_PLAN.md) | 已更新 / Superseded | `4c9ea8c`, `ae35ede` | [工作流 / Workflows](../../.github/workflows/) |
| 2026-09-25 | [文件边界 / File I/O design](FILE_IO_BOUNDARY_LLD.md) | 已实现 / Implemented | `a755665`, `7d140dc` | [文件服务 / DatasetStore](../../lib/services/dataset_store.dart) |
| 2026-09-25 | [分层执行 / Layer migration](CODE_STRUCTURE_REFACTOR_PLAN.md) | 已合入 / Merged | [#107](https://github.com/Joycai/sd-dataset-training-tool/pull/107) | [检查器 / Checker](../../tool/check_layers.dart) |
| 2026-09-25 | [分层设计 / Layer design](CODE_STRUCTURE_REFACTOR_LLD.md) | 已更新 / Superseded | `da89230` | [架构 / Architecture](../ARCHITECTURE.md) |
| 2026-07-26 | [助手接入 / Agent integration](LLM_AGENT_INTEGRATION_PLAN.md) | 初版实现 / Initial implementation | `79dab0f` | [助手 / Agent](../../lib/agent/) |
| 2026-07-22 | [打标服务接入 / Tagger integration](AI_TAGGER_INTEGRATION_PLAN.md) | 初版实现 / Initial implementation | `92198ff` | [接口 / API](../../AiApiServer/API.md) |

[pr141]: https://github.com/Joycai/sd-dataset-training-tool/pull/141
