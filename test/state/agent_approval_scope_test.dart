import 'dart:async';
import 'dart:io';

import 'package:dataset_training_tool/models/caption_type.dart';
import 'package:dataset_training_tool/models/llm_models.dart';
import 'package:dataset_training_tool/services/dataset_store.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/state/agent_chat_state.dart';
import 'package:dataset_training_tool/state/ai_tagger_state.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/state/dataset_state.dart';
import 'package:dataset_training_tool/state/tag_ops.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../agent/agent_session_test.dart' show FakeLlmClient;

class _CountingStore extends DatasetStore {
  final List<String> readCaptionPaths = [];

  @override
  Future<String?> readCaption(String captionPath) {
    readCaptionPaths.add(captionPath);
    return super.readCaption(captionPath);
  }
}

Future<
  ({
    AppState app,
    DatasetState dataset,
    TagOps tags,
    AiTaggerState ai,
    AgentChatState chat,
    _CountingStore store,
    Directory temp,
  })
>
_setupHarness(FakeLlmClient client, {List<CaptionType>? types}) async {
  SharedPreferences.setMockInitialValues({});
  final settings = SettingsService();
  final app = AppState(settings);
  await app.loadSettings();
  if (types != null) {
    await app.updateCaptionTypes(types);
  }
  await app.updateLlmProviders([
    const LlmProvider(
      id: 'fake',
      name: 'Fake',
      models: [LlmModelConfig(id: 'fake', modelId: 'fake')],
    ),
  ]);
  final temp = await Directory.systemTemp.createTemp('approval_scope_');
  addTearDown(() => temp.delete(recursive: true));
  for (final folder in ['a', 'b']) {
    await Directory(p.join(temp.path, folder)).create();
    await File(p.join(temp.path, folder, '1.png')).writeAsBytes([1]);
    await File(p.join(temp.path, folder, '1.txt')).writeAsString('original');
  }
  await app.setBrowsingDirectory(temp.path);
  final store = _CountingStore();
  final dataset = DatasetState(store: store);
  await dataset.scan(
    directoryPath: temp.path,
    recursive: true,
    captionExtension: '.txt',
  );
  final ai = AiTaggerState(settings);
  final tags = TagOps(dataset: dataset);
  final chat = AgentChatState(
    app: app,
    dataset: dataset,
    tagOps: tags,
    aiTagger: ai,
    clients: {LlmApiKind.openaiCompat: client},
  );
  addTearDown(chat.dispose);
  addTearDown(tags.dispose);
  addTearDown(ai.dispose);
  addTearDown(dataset.dispose);
  return (
    app: app,
    dataset: dataset,
    tags: tags,
    ai: ai,
    chat: chat,
    store: store,
    temp: temp,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final change in ['scope', 'caption', 'stop']) {
    test('pending approval refuses $change changes', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsService();
      final app = AppState(settings);
      await app.loadSettings();
      await app.updateLlmProviders([
        const LlmProvider(
          id: 'fake',
          name: 'Fake',
          models: [LlmModelConfig(id: 'fake', modelId: 'fake')],
        ),
      ]);
      final temp = await Directory.systemTemp.createTemp('approval_scope_');
      addTearDown(() => temp.delete(recursive: true));
      for (final folder in ['a', 'b']) {
        await Directory(p.join(temp.path, folder)).create();
        await File(p.join(temp.path, folder, '1.png')).writeAsBytes([1]);
        await File(
          p.join(temp.path, folder, '1.txt'),
        ).writeAsString('original');
      }
      await app.setBrowsingDirectory(temp.path);
      final dataset = DatasetState();
      await dataset.scan(
        directoryPath: temp.path,
        recursive: true,
        captionExtension: '.txt',
      );
      dataset.setSubdirectory('a');
      final ai = AiTaggerState(settings);
      final tags = TagOps(dataset: dataset);
      final client = FakeLlmClient([
        [
          ToolCallsReady([
            const ChatToolCall(
              id: 'write',
              name: 'edit_captions',
              argumentsJson: '{"add":["new"]}',
            ),
          ]),
          StreamDone(),
        ],
        [TextDelta('done'), StreamDone()],
      ]);
      final chat = AgentChatState(
        app: app,
        dataset: dataset,
        tagOps: tags,
        aiTagger: ai,
        clients: {LlmApiKind.openaiCompat: client},
      );
      addTearDown(chat.dispose);
      addTearDown(tags.dispose);
      addTearDown(ai.dispose);
      addTearDown(dataset.dispose);
      final pending = Completer<void>();
      chat.addListener(() {
        if (chat.pendingConfirm != null && !pending.isCompleted) {
          pending.complete();
        }
      });
      final run = chat.send('edit');
      await pending.future.timeout(const Duration(seconds: 5));
      if (change == 'scope') dataset.setSubdirectory('b');
      if (change == 'caption') {
        await File(
          p.join(temp.path, 'a', '1.txt'),
        ).writeAsString('external edit');
      }
      if (change == 'stop') {
        chat.stopRun();
      } else {
        chat.resolveConfirm(allow: true);
      }
      await run;
      expect(
        await File(p.join(temp.path, 'a', '1.txt')).readAsString(),
        change == 'caption' ? 'external edit' : 'original',
      );
      expect(
        await File(p.join(temp.path, 'b', '1.txt')).readAsString(),
        'original',
      );
      expect(chat.busy, false);
    });
  }

  test(
    'non-caption write tool does not snapshot captions and ignores unrelated caption edits',
    () async {
      final client = FakeLlmClient([
        [
          ToolCallsReady([
            const ChatToolCall(
              id: 'rm',
              name: 'remove_library_tags',
              argumentsJson: '{"tags":["keep_me"]}',
            ),
          ]),
          StreamDone(),
        ],
        [TextDelta('done'), StreamDone()],
      ]);
      final h = await _setupHarness(client);
      await h.app.addCommonTags(['keep_me']);
      h.store.readCaptionPaths.clear();

      final pending = Completer<void>();
      h.chat.addListener(() {
        if (h.chat.pendingConfirm != null && !pending.isCompleted) {
          pending.complete();
        }
      });

      final run = h.chat.send('remove library tag');
      await pending.future.timeout(const Duration(seconds: 5));
      expect(h.store.readCaptionPaths, isEmpty);

      await File(
        p.join(h.temp.path, 'a', '1.txt'),
      ).writeAsString('external edit');
      h.chat.resolveConfirm(allow: true);
      await run;

      expect(h.store.readCaptionPaths, isEmpty);
      expect(h.app.commonTags, isNot(contains('keep_me')));
    },
  );

  test('single-image write_caption only snapshots target image', () async {
    final client = FakeLlmClient([
      [
        ToolCallsReady([
          const ChatToolCall(
            id: 'w1',
            name: 'write_caption',
            argumentsJson: '{"path":"a/1.png","caption":"updated"}',
          ),
        ]),
        StreamDone(),
      ],
      [TextDelta('done'), StreamDone()],
    ]);
    final h = await _setupHarness(client);
    h.store.readCaptionPaths.clear();

    final pending = Completer<void>();
    h.chat.addListener(() {
      if (h.chat.pendingConfirm != null && !pending.isCompleted) {
        pending.complete();
      }
    });

    final run = h.chat.send('rewrite a/1');
    await pending.future.timeout(const Duration(seconds: 5));
    // Unrelated image b/1.txt must not be read.
    expect(h.store.readCaptionPaths, [p.join(h.temp.path, 'a', '1.txt')]);

    // Editing b/1.txt while approval is pending does not block a/1.png.
    await File(
      p.join(h.temp.path, 'b', '1.txt'),
    ).writeAsString('unrelated edit');
    h.chat.resolveConfirm(allow: true);
    await run;

    expect(
      await File(p.join(h.temp.path, 'a', '1.txt')).readAsString(),
      'updated',
    );
    expect(
      await File(p.join(h.temp.path, 'b', '1.txt')).readAsString(),
      'unrelated edit',
    );
  });

  test(
    'single-image write_caption still blocks when target caption changes',
    () async {
      final client = FakeLlmClient([
        [
          ToolCallsReady([
            const ChatToolCall(
              id: 'w1',
              name: 'write_caption',
              argumentsJson: '{"path":"a/1.png","caption":"updated"}',
            ),
          ]),
          StreamDone(),
        ],
        [TextDelta('done'), StreamDone()],
      ]);
      final h = await _setupHarness(client);
      final pending = Completer<void>();
      h.chat.addListener(() {
        if (h.chat.pendingConfirm != null && !pending.isCompleted) {
          pending.complete();
        }
      });

      final run = h.chat.send('rewrite a/1');
      await pending.future.timeout(const Duration(seconds: 5));
      await File(
        p.join(h.temp.path, 'a', '1.txt'),
      ).writeAsString('external edit');
      h.chat.resolveConfirm(allow: true);
      await run;

      expect(
        await File(p.join(h.temp.path, 'a', '1.txt')).readAsString(),
        'external edit',
      );
    },
  );

  test('edit_captions only snapshots the targeted extension', () async {
    const types = [
      CaptionType(id: CaptionType.defaultId, name: 'WD14', extension: '.txt'),
      CaptionType(
        id: 'nlp',
        name: 'NLP',
        extension: '.ntxt',
        format: CaptionFormat.prose,
      ),
    ];
    final client = FakeLlmClient([
      [
        ToolCallsReady([
          const ChatToolCall(
            id: 'e1',
            name: 'edit_captions',
            argumentsJson: '{"extension":".txt","add":["new"]}',
          ),
        ]),
        StreamDone(),
      ],
      [TextDelta('done'), StreamDone()],
    ]);
    final h = await _setupHarness(client, types: types);
    await File(p.join(h.temp.path, 'a', '1.ntxt')).writeAsString('prose a');
    h.store.readCaptionPaths.clear();

    final pending = Completer<void>();
    h.chat.addListener(() {
      if (h.chat.pendingConfirm != null && !pending.isCompleted) {
        pending.complete();
      }
    });

    final run = h.chat.send('edit txt');
    await pending.future.timeout(const Duration(seconds: 5));
    expect(
      h.store.readCaptionPaths.every((path) => path.endsWith('.txt')),
      isTrue,
    );

    // Editing an unrelated .ntxt file does not block the .txt edit.
    await File(p.join(h.temp.path, 'a', '1.ntxt')).writeAsString('prose b');
    h.chat.resolveConfirm(allow: true);
    await run;

    expect(
      await File(p.join(h.temp.path, 'a', '1.txt')).readAsString(),
      contains('new'),
    );
    expect(
      await File(p.join(h.temp.path, 'a', '1.ntxt')).readAsString(),
      'prose b',
    );
  });
}
