# 测试指南 / Testing Dataset Toolkit

[开发指南 / Developer guide](README.md) · [架构 / Architecture](ARCHITECTURE.md)

在仓库根目录执行。先运行所改模块的测试，再执行对应的完整检查。下列命令适用于本地工作区，远程配置以各工作流为准。

Run commands at the repository root. Start with the affected tests, then run the full checks for that component. The linked workflows define the remote jobs.

## 桌面应用 / Desktop app

从 [pubspec.yaml](../pubspec.yaml) 读取精确的 Flutter 版本，使用同一 SDK 的 Dart。生成后检查本地化差异。若变更符合预期，请将 ARB 与生成文件一起提交，[CI](../.github/workflows/ci.yml) 要求再次生成后工作区没有本地化差异。

Use the exact Flutter version in the manifest and its bundled Dart. Review generated changes and commit intentional ARB and generated file updates together. CI requires a clean localization directory after regeneration.

```sh
flutter pub get
flutter gen-l10n
git status --porcelain lib/l10n
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze
dart run tool/check_layers.dart
flutter test
```

Linux CI 用 `flutter test -j "$(nproc)"` 并行运行。重现顺序问题时记录随机种子和测试路径。只适用于大小写不敏感文件系统的重命名测试会在其他文件系统上跳过。

Linux CI uses all logical CPUs. Record the seed and path when reproducing ordering issues. A case-only rename test skips on filesystems where names differing only by case are distinct.

```sh
flutter test test/views/dialogs/tag_dictionary_dialog_test.dart --test-randomize-ordering-seed=7
flutter test test/state/caption_write_safety_test.dart
flutter test test/tool/check_layers_test.dart
```

## 异步与数据安全 / Async and data safety

- 先让用例在原逻辑上复现，再验证修复。模拟网络，使用临时目录和虚构密钥。写入测试同时断言磁盘、当前编辑器、索引及可撤销范围。
  Reproduce the failure before the fix. Use mock HTTP, temporary directories and synthetic credentials. For writes, verify the file, editor, index and undo scope.
- 有任务 Future 时等待任务本身。用 `Completer` 暂停最后一次请求或写入，断言中间状态，最后在 `finally` 中放行。用例结束时释放控制器、订阅和临时资源。
  Await the action's future. Hold the last request or write with a completer, assert the intermediate state and release it in `finally`. Clean up controllers, subscriptions and temporary data.
- 真实 I/O 放进 `tester.runAsync`。没有完成信号时，使用 [pumpUntilReal](../test/support/pump_until.dart) 观察最终状态并设置超时原因。内存标记出现时写入可能还未完成。若 `runAsync` 已记录异常并返回空值，停止后续等待，保留原错误。
  Use `tester.runAsync` for real I/O. Where no completion future exists, pump until an observable final state with a diagnostic timeout. An in-memory update can precede the last write. Stop waiting if the framework has already captured an error.
- 手势、动画、自动保存和增量通知由测试时钟推进。用 `tester.pump(duration)` 跨过具体期限，进度动画持续时避免调用 `pumpAndSettle`。
  Advance gestures, animations, autosave and coalescing timers with the test clock. Pump across the deadline and avoid settling an active spinner.

[慢写示例 / Slow write](../test/views/dialogs/tag_dictionary_dialog_test.dart) · [通知合并 / Coalescing](../test/agent/agent_stream_coalesce_test.dart) · [工作台 / Workbench](../test/widget_test.dart)

## Python 服务 / Python server

在独立的 Python 3.11 环境运行。[后端 CI](../.github/workflows/server.yml) 执行编译、Ruff 和测试。元数据检查是额外的本地要求。HTTP 用例使用真实 Flask 路由和序列化，模拟模型和设备，无需下载权重。

Use an isolated Python 3.11 environment. Run the server workflow checks and the additional local metadata validation. HTTP tests use real Flask dispatch and serialization with simulated inference. Report real hardware or provider testing separately.

```sh
python -m pip install -r AiApiServer/requirements-test.txt
python -m compileall -q AiApiServer
pipx run ruff check AiApiServer
python .agents/skills/update-models/scripts/check_metadata.py
python -m unittest discover -s AiApiServer/tests -p 'test_*.py'
```

如已有 Ruff，可用 `ruff check AiApiServer`。模型目录或元数据变更还应遵守[后端约定](../AiApiServer/AGENTS.md)。

An installed Ruff also works. Follow the backend instructions for catalog or model metadata changes.

## 文档 / Documentation

[文档工作流](../.github/workflows/docs.yml) 覆盖以 main 为目标的 PR 和 main 上的推送。前两步只需 Git 和 Python 3.11 标准库。后两步用轻量依赖验证[接口示例](../AiApiServer/test.http)。

The docs workflow runs for pull requests targeting main and pushes to main. The first two checks only require Git and the Python 3.11 standard library. The last two verify HTTP examples with the lightweight server test dependencies.

```sh
python tool/check_docs.py
python -m unittest discover -s test/tool -p 'test_check_docs.py'
python -m pip install -r AiApiServer/requirements-test.txt
python -m unittest discover -s AiApiServer/tests -p 'test_http_contract.py'
```

[检查器](../tool/check_docs.py) 包含未被 Git 忽略的新增文档。使用带扩展名的相对链接。双语首页与 Wiki 每个二级标题前单独写一行相同的 `<!-- section: stable-id -->`，保留标题层级及顺序。新增页面对在检查器中登记，新增计划列入[索引](plans/README.md)。历史计划保留原版工具链记录。外部网址、翻译语义与实际 GPU 推理需要另行验证。

The checker includes untracked documents unless Git ignores them. Use relative links with file extensions. Give matching README and wiki sections the same stable comment on the line before each level-two heading. Keep heading order and depth aligned. Register new page pairs in the checker and index new plans. Historical plans retain their original toolchain references. Review external URLs, translation accuracy and real GPU inference separately.

### 文档校验范围 / Documentation checks

- 同仓库 `blob/main`、`tree/main` 和相对链接按当前检出内容验证。代码围栏中的示例标题和 HTML 锚点不算链接目标。
  The checker resolves same-repository `blob/main`, `tree/main` and relative links against the checkout. Headings and HTML anchors inside fenced examples do not count.
- 双语章节校验快捷键、本机地址、关键参数和选定的风险提示。自动保存时间和历史容量读取 Dart 常量。修改被校验的安全提示或章节 ID 时，同步审阅两种语言及 `guide_facts` 中的匹配规则。
  Matching sections check shortcuts, loopback URLs, key parameters and selected safety warnings. Autosave timing and history capacity come from Dart constants. When revising protected wording or section IDs, review both languages and the patterns in `guide_facts`.
- 服务启动示例用实际命令行解析器验证选项名、值类型与选项范围。请把每条命令写在一行，并用反引号或代码块包裹。
  The server parser checks option names, value types and choices. Keep each launch command on one line in inline code or a fenced example.
- [API 索引](../AiApiServer/API.md)的请求方法、路径、查询串和顺序必须与示例一致。用行内代码标明请求字段、响应顶层字段和兼容别名。在对应路径所在行列出专用请求字段，共用参数可以集中说明。HTTP 用例通过实际 Flask 路由执行示例，并核对响应字段。
  Keep the API index in the same order as the examples, including methods, paths and query strings. Use inline code for request fields, top-level response keys and the legacy alias. Put endpoint-specific request fields on the same line as their path. Document shared parameters together. HTTP tests replay the examples through Flask and check the response keys.
- 仅修改[架构表](ARCHITECTURE.md)也会触发桌面 CI。本地使用上述 Flutter 环境运行 `flutter test test/tool/check_layers_test.dart`，核对表格和依赖规则。
  An architecture-only change also triggers desktop CI. With the Flutter setup above, run `flutter test test/tool/check_layers_test.dart` locally to compare the table with the dependency rules.
