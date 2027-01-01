import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dataset_training_tool/main.dart';
import 'package:dataset_training_tool/services/ai_tagger_service.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/state/ai_tagger_state.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/state/batch_tag_state.dart';
import 'package:dataset_training_tool/state/dataset_state.dart';
import 'package:dataset_training_tool/state/editor_session.dart';
import 'package:dataset_training_tool/state/tag_ops.dart';
import 'package:dataset_training_tool/views/panels/assets_panel.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late File a, b, caption;
  late DatasetState dataset;
  late EditorSession editor;
  late TagOps ops;
  late AiTaggerState ai;
  late BatchTagState batch;
  late int requests;
  Future<void> Function()? duringSecond;

  Future<void> scan() => dataset.scan(
    directoryPath: root.path,
    recursive: false,
    captionExtension: '.txt',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('caption_write_');
    a = await File('${root.path}/a.png').writeAsBytes([1]);
    b = await File('${root.path}/b.png').writeAsBytes([2]);
    caption = await File('${root.path}/a.txt').writeAsString('old');
    dataset = DatasetState();
    await scan();
    editor = EditorSession(store: dataset.store)
      ..autoSaveEnabled = false
      ..onSaved = dataset.updateCaptionText;
    await editor.load(a, '.txt');
    ops = TagOps(
      dataset: dataset,
      beforeMutate: () async {
        expect(await editor.flush(), isTrue);
      },
    );
    ai = AiTaggerState(SettingsService());
    await ai.setModelName('m');
    requests = 0;
    duringSecond = null;
    final client = MockClient((_) async {
      if (++requests == 2) await duringSecond?.call();
      return http.Response(
        jsonEncode({
          'Success': true,
          'Result': [
            {
              'ModelName': 'm',
              'Tags': [
                {'Tag': 'ai$requests', 'Probability': 0.99},
              ],
            },
          ],
        }),
        200,
      );
    });
    batch = BatchTagState(
      dataset: dataset,
      ai: ai,
      settings: SettingsService(),
      tagOps: ops,
      beforeMutate: editor.flush,
      service: AiTaggerService(client: client),
    );
    await batch.setMode(BatchTagMode.overwrite);
  });
  tearDown(() async {
    batch.dispose();
    ai.dispose();
    ops.dispose();
    editor.dispose();
    dataset.dispose();
    await root.delete(recursive: true);
  });

  testWidgets(
    'workbench save shortcut preserves a committed caption before batch publication',
    (tester) async {
      final app = AppState(SettingsService());
      await app.loadSettings();
      addTearDown(app.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: app,
          child: const DatasetToolkitApp(),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(AssetsPanel));
      final current = context.read<EditorSession>();
      final state = context.read<DatasetState>();
      await tester.runAsync(() async {
        await state.scan(
          directoryPath: root.path,
          recursive: false,
          captionExtension: '.txt',
        );
        final loaded = Completer<void>();
        void check() {
          if (current.image != null && !loaded.isCompleted) loaded.complete();
        }

        current.addListener(check);
        state.select(a.path);
        await loaded.future.timeout(const Duration(seconds: 5));
        current.removeListener(check);
        await state.store.writeCaption(caption.path, 'old, ai');
        state.queueCaptionWrite(caption.path, 'old, ai', null);
        expect(current.tags, ['old', 'ai']);
        final modifier = Platform.isMacOS
            ? LogicalKeyboardKey.metaLeft
            : LogicalKeyboardKey.controlLeft;
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(modifier);
        await current.flush();
        expect(await caption.readAsString(), 'old, ai');
        current.applyTag('manual');
        await current.flush();
        state.publishCaptionWrites();
        expect(await caption.readAsString(), 'old, ai, manual');
        expect(state.tagsOf(a.path), ['old', 'ai', 'manual']);
      });
      await tester.pumpWidget(const SizedBox());
    },
  );

  test(
    'save of a clean editor cannot revert an in-progress AI write',
    () async {
      duringSecond = editor.save;
      await batch.run(files: [a, b], operationLabel: 'batch');
      expect(await caption.readAsString(), 'ai1');
      expect(dataset.tagsOf(a.path), ['ai1']);
      await editor.load(a, '.txt');
      await editor.save();
      expect(await caption.readAsString(), 'ai1');
    },
  );

  test(
    'saving a missing caption can create it but never truncate a later creation',
    () async {
      await editor.load(b, '.txt');
      final file = File(editor.captionPath);
      await file.writeAsString('added elsewhere');
      await editor.save();
      expect(await file.readAsString(), 'added elsewhere');
      await file.delete();
      await editor.load(b, '.txt');
      await editor.save();
      expect(await file.exists(), isTrue);
    },
  );

  test(
    'undo protects edits saved during a batch and retries the conflict',
    () async {
      duringSecond = () async {
        editor.captionController.text = 'newer';
        await editor.save();
      };
      await batch.run(files: [a, b], operationLabel: 'batch');
      final result = await ops.undo();
      expect(await caption.readAsString(), 'newer');
      expect(result.failed, 1);
      expect(result.restored, 1);
      expect(ops.canUndo, isTrue);
      expect(ops.canRedo, isFalse);
      expect(dataset.tagsOf(a.path), ['newer']);
      expect(dataset.tagsOf(b.path), isEmpty);
      await caption.writeAsString('ai1');
      expect((await ops.undo()).failed, 0);
      expect(await caption.readAsString(), 'old');
      expect(ops.canRedo, isTrue);
    },
  );

  test('redo refuses to overwrite a later edit', () async {
    await ops.rewriteOne(a.path, 'updated', label: 'apply');
    await ops.undo();
    editor.captionController.text = 'newer';
    await editor.save();
    final redo = await ops.redo();
    expect(await caption.readAsString(), 'newer');
    expect(redo.failed, 1);
    expect(ops.canRedo, isTrue);
  });

  test(
    'ambiguous image targets are skipped but unambiguous images run',
    () async {
      final alias = await File('${root.path}/a.jpg').writeAsBytes([3]);
      await scan();
      expect(dataset.allFiles, hasLength(3));
      await batch.run(files: dataset.allFiles, operationLabel: 'batch');
      expect(await caption.readAsString(), 'old');
      expect(requests, 1);
      expect(batch.failed, 2);
      expect(batch.changed, 1);
      expect((await ops.undo()).restored, 1);
      expect((await ops.redo()).restored, 1);
      expect(dataset.tagsOf(a.path), dataset.tagsOf(alias.path));
      expect(await caption.readAsString(), 'old');
      await batch.setMode(BatchTagMode.recognizeOnly);
      await batch.run(files: dataset.allFiles, operationLabel: 'recognize');
      expect(requests, 4);
    },
  );

  test(
    'one shared caption is rewritten once and all image rows track edits and replay',
    () async {
      final alias = await File('${root.path}/a.jpg').writeAsBytes([3]);
      await scan();
      editor.applyTag('shared');
      await editor.save();
      expect(dataset.tagsOf(alias.path), ['old', 'shared']);
      final changed = <String>{};
      ops.onCaptionsChanged = changed.addAll;
      final result = await ops.replaceEverywhere(
        'old',
        'new',
        label: 'replace',
      );
      expect(result.changed, 1);
      expect(changed, {alias.path, a.path});
      expect(dataset.tagsOf(alias.path), ['new', 'shared']);
      expect(dataset.tagsOf(a.path), dataset.tagsOf(alias.path));
      expect((await ops.undo()).restored, 1);
      expect(await caption.readAsString(), 'old, shared');
      expect(dataset.tagsOf(a.path), dataset.tagsOf(alias.path));
      expect((await ops.redo()).restored, 1);
      expect(await caption.readAsString(), 'new, shared');
      expect(dataset.tagsOf(a.path), dataset.tagsOf(alias.path));
    },
  );
}
