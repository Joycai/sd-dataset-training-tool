import 'dart:async';
import 'dart:io';

import 'package:dataset_training_tool/main.dart';
import 'package:dataset_training_tool/models/caption_type.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/state/dataset_state.dart';
import 'package:dataset_training_tool/state/editor_session.dart';
import 'package:dataset_training_tool/state/tag_ops.dart';
import 'package:dataset_training_tool/views/panels/assets_panel.dart';
import 'package:dataset_training_tool/views/panels/tag_library_panel.dart';
import 'package:dataset_training_tool/widgets/resize_handle.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_until.dart';

/// Missing folders never trigger a dataset notification. Observe completion
/// of the real existence check before asserting that no scan was started.
class _DirectoryProbe implements Directory {
  _DirectoryProbe(this.directory);

  final Directory directory;
  bool? result;

  @override
  Future<bool> exists() async {
    return result = await directory.exists();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<AppState> _createAppState({Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final appState = AppState(SettingsService());
  await appState.loadSettings();
  return appState;
}

Widget _wrapApp(AppState appState) {
  return ChangeNotifierProvider.value(
    value: appState,
    child: const DatasetToolkitApp(),
  );
}

Future<void> _waitFor(
  Listenable source,
  bool Function() pending,
  VoidCallback action,
) async {
  final done = Completer<void>();
  void check() {
    if (!done.isCompleted && !pending()) done.complete();
  }

  source.addListener(check);
  try {
    action();
    check();
    await done.future.timeout(const Duration(seconds: 5));
  } finally {
    source.removeListener(check);
  }
}

void main() {
  testWidgets('switching back to the active type beats a pending scan', (
    tester,
  ) async {
    final app = await _createAppState();
    await tester.pumpWidget(_wrapApp(app));
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(AssetsPanel));
    final dataset = context.read<DatasetState>();
    final session = context.read<EditorSession>();
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('pick_');
      addTearDown(() => dir.delete(recursive: true));
      final image = await File('${dir.path}/a.png').create();
      await app.setBrowsingDirectory(dir.path);
      await app.updateCaptionTypes([
        ...app.captionTypes,
        const CaptionType(
          id: 'json',
          extension: '.json',
          format: CaptionFormat.json,
        ),
      ]);
      await app.setActiveCaptionType(CaptionType.defaultId);
      await _waitFor(
        session,
        () => session.image == null,
        () => dataset.select(image.path),
      );
      final started = Completer<void>();
      void onScan() {
        if (dataset.isLoading && !started.isCompleted) started.complete();
      }

      dataset.addListener(onScan);
      final first = app.setActiveCaptionType('json');
      await started.future;
      dataset.removeListener(onScan);
      await app.setActiveCaptionType(CaptionType.defaultId);
      await first;
      expect(app.captionExtension, '.txt');
      expect(dataset.captionExtension, '.txt');
      expect(session.captionPath, '${dir.path}/a.txt');
      expect(await app.settingsService.loadActiveCaptionTypeId(), isNull);
    });
    await tester.pumpWidget(const SizedBox());
  });

  for (final blocked in [false, true]) {
    testWidgets(
      'settings reset saves and closes the dataset or aborts (blocked=$blocked)',
      (tester) async {
        final app = await _createAppState();
        await tester.pumpWidget(_wrapApp(app));
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(AssetsPanel));
        final dataset = context.read<DatasetState>();
        final session = context.read<EditorSession>();
        await tester.runAsync(() async {
          final dir = await Directory.systemTemp.createTemp('reset_');
          addTearDown(() => dir.delete(recursive: true));
          final image = await File('${dir.path}/a.png').create();
          final caption = File('${dir.path}/a.alt');
          await app.setBrowsingDirectory(dir.path);
          await app.updateCaptionTypes([
            ...app.captionTypes,
            const CaptionType(id: 'alt', extension: '.alt'),
          ]);
          await app.setActiveCaptionType('alt');
          await _waitFor(
            session,
            () => session.image == null,
            () => dataset.select(image.path),
          );
          if (blocked) await Directory(caption.path).create();
          session.applyTag('draft');
          expect(await app.resetSettings(), !blocked);
          if (blocked) {
            expect(app.captionExtension, '.alt');
            expect(dataset.rootPath, dir.path);
            expect(session.captionPath, caption.path);
            expect(session.captionController.text, 'draft');
            expect(await app.settingsService.loadActiveCaptionTypeId(), 'alt');
            await Directory(caption.path).delete();
            expect(await app.resetSettings(), isTrue);
          }
          expect(app.browsingDirectory, isNull);
          expect(app.captionExtension, '.txt');
          expect(dataset.rootPath, isNull);
          expect(dataset.captionExtension, app.captionExtension);
          expect(session.format, app.captionFormat);
          expect(dataset.selectedPath, isNull);
          expect(session.image, isNull);
          expect(await caption.readAsString(), 'draft');
        });
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  for (final blocked in [false, true]) {
    testWidgets(
      'type switch commits edits made during scan (blocked=$blocked)',
      (tester) async {
        final app = await _createAppState();
        await tester.pumpWidget(_wrapApp(app));
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(AssetsPanel));
        final dataset = context.read<DatasetState>();
        final session = context.read<EditorSession>();
        await tester.runAsync(() async {
          final dir = await Directory.systemTemp.createTemp('switch_scan_');
          addTearDown(() => dir.delete(recursive: true));
          final image = await File('${dir.path}/001.png').create();
          final json = await File(
            '${dir.path}/001.json',
          ).writeAsString('{"caption":"new"}');
          final txt = File('${dir.path}/001.txt');
          await app.setBrowsingDirectory(dir.path);
          await app.updateCaptionTypes([
            ...app.captionTypes,
            const CaptionType(
              id: 'json',
              extension: '.json',
              format: CaptionFormat.json,
            ),
          ]);
          await dataset.scan(
            directoryPath: dir.path,
            recursive: false,
            captionExtension: '.txt',
          );
          await _waitFor(
            session,
            () => session.image == null,
            () => dataset.select(image.path),
          );
          if (blocked) await Directory(txt.path).create();
          var edited = false;
          void editDuringScan() {
            if (dataset.isLoading && !edited) {
              edited = true;
              session.applyTag('pending');
            }
          }

          dataset.addListener(editDuringScan);
          await app.setActiveCaptionType('json');
          dataset.removeListener(editDuringScan);
          expect(edited, isTrue);
          if (blocked) {
            expect(session.hasFailedWrite, isTrue);
            expect(session.captionController.text, 'pending');
            expect(app.captionExtension, '.txt');
            expect(dataset.captionExtension, '.txt');
            expect(dataset.isLoading, isFalse);
            await Directory(txt.path).delete();
            await app.setActiveCaptionType('json');
          }
          expect(session.captionPath, json.path);
          expect(app.captionExtension, '.json');
          expect(dataset.captionExtension, '.json');
          expect(dataset.tagsOf(image.path), ['new']);
          expect(await txt.readAsString(), 'pending');
          expect(await json.readAsString(), '{"caption":"new"}');
        });
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'newer type wins a scan race and a read error still allows navigation',
    (tester) async {
      final app = await _createAppState();
      await tester.pumpWidget(_wrapApp(app));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(AssetsPanel));
      final dataset = context.read<DatasetState>();
      final session = context.read<EditorSession>();
      await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('switch_race_');
        addTearDown(() => dir.delete(recursive: true));
        final image = await File('${dir.path}/001.png').create();
        final broken = await File('${dir.path}/001.json').writeAsBytes([0xff]);
        await app.setBrowsingDirectory(dir.path);
        await app.updateCaptionTypes([
          ...app.captionTypes,
          const CaptionType(
            id: 'prose',
            extension: '.ntxt',
            format: CaptionFormat.prose,
          ),
          const CaptionType(
            id: 'json',
            extension: '.json',
            format: CaptionFormat.json,
          ),
        ]);
        await dataset.scan(
          directoryPath: dir.path,
          recursive: false,
          captionExtension: '.txt',
        );
        await _waitFor(
          session,
          () => session.image == null,
          () => dataset.select(image.path),
        );
        final started = Completer<void>();
        void onScan() {
          if (dataset.isLoading && !started.isCompleted) {
            session.applyTag('pending');
            started.complete();
          }
        }

        dataset.addListener(onScan);
        final first = app.setActiveCaptionType('prose');
        await started.future;
        dataset.removeListener(onScan);
        await app.setActiveCaptionType('json');
        await first;
        expect(app.captionExtension, '.json');
        expect(dataset.captionExtension, '.json');
        expect(session.captionPath, broken.path);
        expect(session.saveState, SaveState.error);
        expect(session.hasFailedWrite, isFalse);
        final modifier = Platform.isMacOS
            ? LogicalKeyboardKey.metaLeft
            : LogicalKeyboardKey.controlLeft;
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(modifier);
        await session.flush();
        expect(await broken.readAsBytes(), [0xff]);
        expect(session.saveState, SaveState.error);
        await app.setActiveCaptionType(CaptionType.defaultId);
        expect(dataset.captionExtension, '.txt');
        expect(session.captionController.text, 'pending');
        expect(await broken.readAsBytes(), [0xff]);

        // Same path, different grammar: a late edit must also refresh the
        // already scanned row for the new format.
        var edited = false;
        void editAgain() {
          if (dataset.isLoading && !edited) {
            edited = true;
            session.captionController.text = 'A new sentence.';
          }
        }

        dataset.addListener(editAgain);
        expect(
          await app.updateCaptionTypes([
            app.captionTypes.first.copyWith(format: CaptionFormat.prose),
            ...app.captionTypes.skip(1),
          ]),
          isTrue,
        );
        dataset.removeListener(editAgain);
        expect(edited, isTrue);
        expect(session.format, CaptionFormat.prose);
        expect(dataset.tagsOf(image.path), ['A new sentence.']);
      });
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'failed save restores the selected subdirectory as well as the image',
    (tester) async {
      final app = await _createAppState();
      await tester.pumpWidget(_wrapApp(app));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(AssetsPanel));
      final dataset = context.read<DatasetState>();
      final session = context.read<EditorSession>();
      await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('scope_save_');
        addTearDown(() => dir.delete(recursive: true));
        final first = await File('${dir.path}/001.png').create();
        await File('${dir.path}/other/002.png').create(recursive: true);
        await dataset.scan(
          directoryPath: dir.path,
          recursive: true,
          captionExtension: '.txt',
        );
        dataset.setSubdirectory('');
        await _waitFor(
          session,
          () => session.image == null,
          () => dataset.select(first.path),
        );
        final blocker = await Directory(session.captionPath).create();
        session.applyTag('pending');
        await _waitFor(
          dataset,
          () => !session.hasFailedWrite || dataset.selectedPath != first.path,
          () => dataset.setSubdirectory('other'),
        );
        expect(dataset.activeSubdirectory, '');
        expect(dataset.scopedFiles.single.path, first.path);
        expect(session.captionController.text, 'pending');
        await blocker.delete();
        await _waitFor(
          session,
          () => session.image != null,
          () => dataset.setSubdirectory('other'),
        );
        expect(dataset.activeSubdirectory, 'other');
        expect(dataset.selectedPath, isNull);
        expect(await File(blocker.path).readAsString(), 'pending');
      });
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('App builds and shows the workbench by default', (
    WidgetTester tester,
  ) async {
    final appState = await _createAppState();

    await tester.pumpWidget(_wrapApp(appState));
    await tester.pumpAndSettle();

    // Assets panel empty state prompts to open a folder; the preview and
    // caption editor both hint at selecting an image.
    expect(find.text('Open Folder'), findsOneWidget);
    expect(find.text('Select an image from the assets panel.'), findsWidgets);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
  });

  testWidgets('reopens the last folder only while it still exists', (
    WidgetTester tester,
  ) async {
    final folder = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('workbench_reopen_'),
    ))!;
    addTearDown(() => folder.deleteSync(recursive: true));
    await tester.runAsync(
      () => File('${folder.path}/001.png').writeAsBytes([0]),
    );

    final openFolder = find.text('Open Folder');
    final loading = find.byType(CircularProgressIndicator);
    final missing = Directory('${folder.path}/missing');
    final probe = _DirectoryProbe(missing);
    final parentZone = Zone.current;
    final absent = await _createAppState(
      prefs: {'browsingDirectory': missing.path},
    );
    await IOOverrides.runZoned(
      () => tester.pumpWidget(_wrapApp(absent)),
      createDirectory: (path) =>
          path == missing.path ? probe : parentZone.run(() => Directory(path)),
    );
    await tester.runAsync(
      () => pumpUntilReal(
        tester,
        () => probe.result != null,
        reason: 'missing last directory check',
      ),
    );
    expect(probe.result, isFalse);
    await tester.pump();
    expect(
      tester.element(find.byType(AssetsPanel)).read<DatasetState>().generation,
      0,
    );
    expect(openFolder, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    final present = await _createAppState(
      prefs: {'browsingDirectory': folder.path},
    );
    await tester.pumpWidget(_wrapApp(present));
    final dataset = tester
        .element(find.byType(AssetsPanel))
        .read<DatasetState>();
    await tester.runAsync(
      () => pumpUntilReal(
        tester,
        () => dataset.rootPath == folder.path && !dataset.isLoading,
        reason: 'scan of the restored folder',
      ),
    );
    expect(dataset.error, isNull);
    expect(dataset.totalCount, 1);
    expect(loading, findsNothing);
    expect(openFolder, findsNothing);
    expect(find.text('001.png'), findsWidgets);
  });

  testWidgets(
    'failed editor save restores the selected asset and permits retry',
    (tester) async {
      final appState = await _createAppState();
      await tester.pumpWidget(_wrapApp(appState));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(AssetsPanel));
      final dataset = context.read<DatasetState>();
      final session = context.read<EditorSession>();
      final ops = context.read<TagOps>();
      await tester.runAsync(() async {
        final folder = await Directory.systemTemp.createTemp('workbench_save_');
        addTearDown(() => folder.delete(recursive: true));
        final first = await File('${folder.path}/001.png').create();
        final second = await File('${folder.path}/002.png').create();
        final broken = await File('${folder.path}/003.png').create();
        await File('${folder.path}/003.txt').writeAsBytes([0xff]);
        await dataset.scan(
          directoryPath: folder.path,
          recursive: false,
          captionExtension: '.txt',
        );

        Future<void> select(File file, bool Function() finished) async {
          final done = Completer<void>();
          void check() {
            if (!done.isCompleted && finished()) done.complete();
          }

          session.addListener(check);
          dataset.addListener(check);
          try {
            dataset.select(file.path);
            await done.future.timeout(const Duration(seconds: 5));
          } finally {
            session.removeListener(check);
            dataset.removeListener(check);
          }
        }

        const json = CaptionType(
          id: 'json',
          extension: '.json',
          format: CaptionFormat.json,
        );
        await appState.updateCaptionTypes([...appState.captionTypes, json]);
        // The first request for 001 will be superseded before its read.
        // Its completion must not treat the old read error as a failed save.
        await select(broken, () => session.image?.path == broken.path);
        expect(session.saveState, SaveState.error);
        dataset.select(first.path);
        dataset.select(second.path);
        await select(first, () => session.image?.path == first.path);
        expect(dataset.selectedPath, first.path);
        await ops.rewriteOne(second.path, 'original', label: 'seed');
        final blocker = await Directory(session.captionPath).create();
        session.applyTag('pending');
        await select(second, () => dataset.selectedPath == first.path);
        expect(session.image?.path, first.path);
        expect(session.saveState, SaveState.error);
        expect(session.captionController.text, 'pending');

        await appState.setActiveCaptionType(json.id);
        expect(appState.captionExtension, '.txt');
        expect(dataset.captionExtension, '.txt');
        expect(session.captionPath, blocker.path);
        final saved = await appState.updateCaptionTypes([
          appState.captionTypes.first.copyWith(format: CaptionFormat.prose),
          json,
        ]);
        expect(saved, isFalse);
        expect(appState.captionFormat, CaptionFormat.tags);

        final rewrite = await ops.rewriteOne(
          second.path,
          'replacement',
          label: 'replace',
        );
        expect(rewrite.failed, isTrue);
        final sweep = await ops.deleteEverywhere('original', label: 'delete');
        expect(sweep.failures.single.captionPath, blocker.path);
        expect((await ops.undo()).retryable, isTrue);
        expect(ops.undoLabel, 'seed');

        await blocker.delete();
        await select(second, () => session.image?.path == second.path);
        expect(dataset.selectedPath, second.path);
        expect(await File(blocker.path).readAsString(), 'pending');
        expect(session.captionController.text, 'original');
      });
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('library tags reach the tag dictionary as local suggestions', (
    WidgetTester tester,
  ) async {
    final appState = await _createAppState();

    await tester.pumpWidget(_wrapApp(appState));
    await tester.pumpAndSettle();

    // addCommonTags mutates the list in place, so the workbench's change
    // check has to notice this by length rather than identity.
    await appState.addCommonTags(['myoc_trigger']);
    await tester.pumpAndSettle();

    final hit = appState.tagDictionary.search('myoc').single;
    expect(hit.name, 'myoc_trigger');
    expect(hit.isLocal, isTrue);
    // In the library, but on no image yet — so it weighs zero and the open
    // dataset reports no usage for it at all.
    expect(hit.count, 0);
    expect(appState.tagDictionary.localUsage('myoc_trigger'), isNull);
  });

  testWidgets('the rail opens settings as a modal and closes it again', (
    WidgetTester tester,
  ) async {
    final appState = await _createAppState();

    await tester.pumpWidget(_wrapApp(appState));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButton<Locale>), findsNothing);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    // The language dropdown only exists inside settings.
    expect(find.byType(DropdownButton<Locale>), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButton<Locale>), findsNothing);
  });

  test('Settings load defaults from empty preferences', () async {
    final appState = await _createAppState();

    expect(appState.captionExtension, '.txt');
    // 1 = the navigator's row list; higher values switch it to the grid.
    expect(appState.crossAxisCount, 1);
    expect(appState.thumbnailFill, isTrue);
    expect(appState.includeSubdirectories, false);
    expect(appState.browsingDirectory, isNull);
    expect(appState.commonTags, isEmpty);
    expect(appState.autoSave, isTrue);
    expect(appState.leftPanelWidth, SettingsService.defaultLeftPanelWidth);
    expect(appState.rightPanelWidth, SettingsService.defaultRightPanelWidth);
    expect(appState.currentLocale, const Locale('en'));
    expect(appState.currentThemeMode, ThemeMode.system);
  });

  testWidgets('Panel resize handles adjust widths and persist them', (
    WidgetTester tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final appState = await _createAppState();
    await tester.pumpWidget(_wrapApp(appState));
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byType(AssetsPanel)).width,
      SettingsService.defaultLeftPanelWidth,
    );

    // Drag the left handle 60px to the right: the assets panel grows by
    // exactly the pointer travel (anchor-based drag, no slop dead zone).
    await tester.drag(find.byType(ResizeHandle).first, const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(AssetsPanel)).width,
      SettingsService.defaultLeftPanelWidth + 60,
    );
    expect(appState.leftPanelWidth, SettingsService.defaultLeftPanelWidth + 60);

    // Drag the right handle 80px to the right: the library shrinks.
    await tester.drag(find.byType(ResizeHandle).last, const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(TagLibraryPanel)).width,
      SettingsService.defaultRightPanelWidth - 80,
    );
    expect(
      appState.rightPanelWidth,
      SettingsService.defaultRightPanelWidth - 80,
    );

    // Widths never shrink below the panel minimum.
    await tester.drag(find.byType(ResizeHandle).last, const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(TagLibraryPanel)).width, 200);
  });

  test('Common tags add/remove persist and de-duplicate', () async {
    final appState = await _createAppState();

    await appState.addCommonTags(['1girl', 'solo', '1girl']);
    expect(appState.commonTags, ['1girl', 'solo']);

    await appState.addCommonTags(['solo', 'highres']);
    expect(appState.commonTags, ['1girl', 'solo', 'highres']);

    await appState.removeCommonTags(['solo']);
    expect(appState.commonTags, ['1girl', 'highres']);
  });

  testWidgets('Workbench shortcuts yield to focused text fields', (
    WidgetTester tester,
  ) async {
    final appState = await _createAppState();
    await tester.pumpWidget(_wrapApp(appState));
    await tester.pumpAndSettle();

    // With no dataset open, navigation / AI / undo shortcuts are no-ops
    // rather than crashes.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    // Focus the assets-panel search field and type; the caret ends at 3.
    final field = find.byType(TextField).first;
    await tester.enterText(field, 'abc');
    await tester.pump();
    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    expect(editable.controller.selection.baseOffset, 3);

    // ArrowLeft must reach the text field (caret moves) instead of being
    // swallowed by the workbench image-navigation shortcut.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(editable.controller.selection.baseOffset, 2);
  });

  test('Dataset filters and selection navigate the visible list', () {
    final dataset = DatasetState();
    expect(dataset.visibleFiles, isEmpty);
    expect(dataset.selectByOffset(1), isNull);
    expect(dataset.selectedVisibleIndex, -1);

    dataset.setQuery('foo');
    expect(dataset.query, 'foo');
    dataset.setFilter(CaptionFilter.untagged);
    expect(dataset.filter, CaptionFilter.untagged);
  });
}
