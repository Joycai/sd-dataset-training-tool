# Flutter 3.50.1 与 material_ui 迁移

范围：把精确 pinned 的 Flutter 从 3.47.8 升到当前 stable 3.50.1，升级全部可解析依赖，并完成 3.50 要求的 Material 库迁移。不动版本号（发布另走 release 分支）。

## 依赖

- Flutter `3.47.8` → `3.50.1`（CI 与 release.yml 都从 pubspec 读这个精确版本）。语言约束保持 `>=3.9.0 <4.0.0` 不动：它决定整个包默认的 Dart language version，改成 `^3.14.0` 会连带切换 formatter 规则（42 个文件重新排版）并触发新的 lint，属于与本次升级无关的全仓改动。
- 直接依赖：file_picker 13.3.0 → 13.4.1、image 4.12.0 → 4.13.1、archive 4.5.2 → 4.7.1；新增 material_ui 1.11.1。
- pubspec 下限对齐 lock 中实际使用的版本：provider ^6.1.5+1、path_provider ^2.1.6、http ^1.6.0、markdown_widget ^2.3.2+8。
- `flutter pub upgrade` 一并刷新 18 项传递依赖。**没有任何直接依赖存在可升的 major 版本**（pub.dev 逐个核对过）；cross_file 0.4.0、material_color_utilities 0.13.1、cli_util 0.6.1、test_api 0.7.15 受上游/SDK 约束锁定，不使用 dependency_overrides。

## 代码迁移

Flutter 3.47 起 Material 库移出 SDK，`package:flutter/material.dart` 被整体标记弃用，替代品是官方 `package:material_ui`。`flutter analyze` 对 info 也失败，所以迁移是升级 SDK 的必要条件，不是可选项。按 material_ui README 的三步走：

1. **导入**：lib/test/tool 共 80 个文件的 `package:flutter/material.dart` 换成 `package:material_ui/material_ui.dart`（等价于 `dart fix --code=migrate_design_widgets`），再按 directives_ordering 排序。
2. **本地化**：`AppLocalizations.localizationsDelegates` 由 gen-l10n 生成，仍然指向 flutter_localizations 的 `GlobalMaterialLocalizations`——它实现的是 SDK 的 `MaterialLocalizations`，material_ui 的 widget 读不到。只挂这份列表时中文locale 完全没有 Material 文案，`showDialog` 直接断言失败。新增手写的 `lib/l10n/delegates.dart`，把生成的 `AppLocalizations.delegate` 与 material_ui 的 `GlobalMaterialLocalizations.delegates`（Material + Cupertino + Widgets）合成 `appLocalizationsDelegates`，lib/test 共 31 处调用点改用它。生成文件本身不动。
3. **旧依赖桥接**：markdown_widget 与 reorderable_grid_view 仍建立在 SDK 的 material 上。
   - `agent_chat_panel.dart` 的 markdown 渲染包一层 `MaterialUiCompatibilityBridge`：markdown_widget 的 `SelectionArea` 要旧版 `MaterialLocalizations`，列表符号读旧版 `Theme`。桥接放在这个唯一的旧依赖边界上，而不是整个 App 的 `MaterialApp.builder`，省掉全app 每次重建多出的一层 Theme/Localizations。该组件被标记弃用只是因为它属于过渡工具，此处带说明的 `// ignore` 是有意为之。
   - `panel_widgets.dart` 新增 `tagDragProxy`，供 caption_panel 与 ai_compare_view 的 `ReorderableWrapperWidget` 使用。包默认的拖拽代理用旧版 `Material` 包裹被拖动的 chip，material_ui 的 ink response 找不到它，拖拽会触发 debugCheckHasMaterial；自建代理保持原来的 elevation 3。

另外 file_picker 13.4.1 弃用 `getDirectoryPath()`，`workbench_view.dart` 改用 `pickDirectory()` + `Uri.toFilePath()`。桌面平台上该方法就是把原生路径包成 file:// URI，但用的是 `Uri.directory`，`toFilePath()` 会带一个尾部分隔符（`D:\ds\`），而旧的 `getDirectoryPath()` 没有。root 字符串会被持久化并被逐字比较——`ImageOperationStore.load` 的 `json['root'] != root` 会让升级前写下的图片操作 journal 在升级后撤销失败——所以取到路径后立刻 `p.normalize`。

## Review 修复

- 上述尾部分隔符（`p.normalize`）。
- `MaterialUiCompatibilityBridge` 从每个 markdown 气泡上移到整个 transcript 的 `ListView.builder` 外层：桥接每次 build 都会重建一份完整的 legacy `ThemeData`，而该面板 watch 了 `AgentChatState`，流式输出时每个 delta 都重建，按气泡挂等于「可见气泡数 × ThemeData」。

## 验证

`flutter pub get`、`flutter gen-l10n`（无生成差异）、`dart format --set-exit-if-changed lib test tool`、`flutter analyze`（0 issue）、`dart run tool/check_layers.dart`（0 违规）、`flutter test`（1044 通过、4 跳过）全部通过。`flutter build windows --debug` 通过。

未做：各平台原生文件对话框的实际点击验证；macOS/Linux 构建。