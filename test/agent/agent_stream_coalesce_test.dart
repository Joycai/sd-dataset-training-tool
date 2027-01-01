import 'dart:async';

import 'package:dataset_training_tool/agent/agent_session.dart';
import 'package:dataset_training_tool/models/llm_models.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/state/agent_chat_state.dart';
import 'package:dataset_training_tool/state/ai_tagger_state.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/state/dataset_state.dart';
import 'package:dataset_training_tool/state/tag_ops.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppState appState;
  late DatasetState dataset;
  late AiTaggerState ai;
  late TagOps tagOps;
  late AgentChatState chat;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    appState = AppState(SettingsService());
    await appState.loadSettings();
    dataset = DatasetState();
    ai = AiTaggerState(SettingsService());
    tagOps = TagOps(dataset: dataset);
    chat = AgentChatState(
      app: appState,
      dataset: dataset,
      tagOps: tagOps,
      aiTagger: ai,
    );
  });

  tearDown(() {
    chat.dispose();
    tagOps.dispose();
    ai.dispose();
    dataset.dispose();
  });

  test(
    'a burst of text deltas coalesces to a handful of notifications',
    () async {
      var notifications = 0;
      chat.addListener(() => notifications++);

      await chat.consumeEventsForTest(
        Stream.fromIterable([
          for (var i = 0; i < 200; i++) AgentTextDelta('word$i '),
          AgentFinished(AgentStopReason.completed),
        ]),
      );

      // The whole burst lands within one coalescing window, so it costs at
      // most one deferred notification; the finish and the cleanup in the
      // finally block notify immediately. Without coalescing this is 201+.
      expect(notifications, lessThan(10));
      // No delta may be lost to the batching.
      expect(chat.entries.last.text, contains('word0'));
      expect(chat.entries.last.text, contains('word199'));
      // Every event still bumps the revision, deferred or not.
      expect(chat.revision, greaterThanOrEqualTo(201));
    },
  );

  testWidgets(
    'a pending delta notification still fires without a structural event',
    (tester) async {
      var notifications = 0;
      chat.addListener(() => notifications++);

      final controller = StreamController<AgentUiEvent>();
      final consumed = chat.consumeEventsForTest(controller.stream);
      controller.add(AgentTextDelta('hello'));
      await tester.pump();
      // The delta's notification is deferred, not dropped: it arrives once the
      // coalescing window elapses even though nothing else happens.
      expect(notifications, 0);
      await tester.pump(const Duration(milliseconds: 60));
      expect(notifications, 1);
      expect(chat.entries.last.text, 'hello');

      await controller.close();
      await consumed;
    },
  );

  testWidgets('a later delta starts a new notification window', (tester) async {
    final messages = <String>[];
    chat.addListener(() => messages.add(chat.entries.last.text));
    final controller = StreamController<AgentUiEvent>();
    final consumed = chat.consumeEventsForTest(controller.stream);
    try {
      for (final text in ['first', 'second']) {
        final count = messages.length;
        controller.add(AgentTextDelta(text));
        controller.add(AgentTextDelta('!'));
        await tester.pump();
        expect(messages, hasLength(count));
        await tester.pump(const Duration(milliseconds: 60));
        expect(messages, hasLength(count + 1));
      }
      expect(messages, ['first!', 'first!second!']);
    } finally {
      await controller.close();
      await consumed;
    }
  });

  testWidgets('structural events notify immediately, not on the delta timer', (
    tester,
  ) async {
    var notifications = 0;
    chat.addListener(() => notifications++);

    final controller = StreamController<AgentUiEvent>();
    final consumed = chat.consumeEventsForTest(controller.stream);
    controller.add(AgentTextDelta('thinking...'));
    controller.add(
      AgentToolStarted(
        const ChatToolCall(id: 'c1', name: 'echo', argumentsJson: '{}'),
      ),
    );
    await tester.pump();
    // The tool card must appear the moment the call starts — it flushes the
    // pending delta along with it instead of waiting out the timer.
    expect(notifications, greaterThanOrEqualTo(1));
    expect(chat.entries.last.toolName, 'echo');
    final immediateCount = notifications;
    await tester.pump(const Duration(milliseconds: 60));
    expect(
      notifications,
      immediateCount,
      reason: 'the delta timer was cancelled',
    );

    await controller.close();
    await consumed;
  });
}
