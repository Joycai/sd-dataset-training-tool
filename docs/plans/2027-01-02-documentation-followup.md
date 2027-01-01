# 文档复核与数据保护 / Documentation follow-up and data safety

基线 / Base `bf01cb6` · [#143](https://github.com/Joycai/sd-dataset-training-tool/pull/143) · [验证指南 / Validation](../TESTING.md)

## 范围 / Scope

| 编号 / ID | 工作与验收 / Work and acceptance |
| --- | --- |
| R01 (P1) | 对原操作整笔检查子目录范围，确认标注和图像撤销目标，纳入切换目录复现。Check the full original scope on replay and cover folder changes in regression tests. |
| R02 (P1) | 预览伴随文件、序号命名和历史影响，覆盖 CSV、日志与替换撤销。Show companions, numbered names and history effects. Test CSV and log files and replacement undo. |
| R03 | 部分导出前报告跳过的翻译词库。Test readable and unreadable glossaries together and warn before a partial export. |
| R04–R06 | 同步中英文保存快捷键、散文处理和可选标签检查。Verify the save shortcut, prose handling and optional tag checks against code in both languages. |
| R07–R08 | 校验双语技术值以及接口文档、示例和实际路由。Check bilingual technical values and compare the API reference and examples with server routes. |
| R09–R11 | 将架构表纳入持续集成，补测代码围栏、锚点、目录链接及命令行参数。Run architecture checks in CI and add negative tests for fenced headings, fragments, directory links and CLI arguments. |

## 验证 / Validation

已完成实现、针对性验证和本地完整 CI 检查。专项测试包含在全量结果中。

Implementation, focused checks and the full local CI run are complete. The totals include the focused suites.

| 检查 / Check | 结果 / Result |
| --- | --- |
| Flutter 3.50.3 / Dart 3.14.3 | 依赖、本地化生成、格式、静态分析和分层检查通过 / Dependency, localization generation, formatting, analysis and layer checks passed |
| Flutter 全量 / Full Flutter suite | 1194 通过，1 项按文件系统跳过 / 1194 passed, 1 filesystem-specific skip |
| 架构 / Architecture | 25 通过，含架构表一致性 / 25 passed including the architecture table check |
| 撤销与图像保护 / Replay and image safety | 103 通过，1 项按文件系统跳过 / 103 passed, 1 filesystem-specific skip |
| 导出与词库 / Export and glossaries | 41 通过 / 41 passed |
| 后端 / Server | 29 通过，含 8 项 HTTP / 29 passed including 8 HTTP tests |
| Python 与元数据 / Python and metadata | 编译、Ruff 和模型元数据检查通过 / Compilation, Ruff and model metadata checks passed |
| 文档与工作流 / Documentation and workflows | 文档校验、15 项测试及 actionlint 通过 / Documentation checker, 15 tests and actionlint passed |
