import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dataset_training_tool/l10n/app_localizations.dart';
import 'package:dataset_training_tool/l10n/delegates.dart';
import 'package:dataset_training_tool/models/caption_type.dart';
import 'package:dataset_training_tool/services/ai_tagger_service.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/state/ai_tagger_state.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/state/batch_tag_state.dart';
import 'package:dataset_training_tool/state/dataset_state.dart';
import 'package:dataset_training_tool/theme/app_theme.dart';
import 'package:dataset_training_tool/views/dialogs/batch_tag_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/pump_until.dart';

/// What the batch dialog says about a run it just finished under a prose
/// caption type. Its own fixture rather than [batch_tag_dialog_test]'s,
/// because this one needs a fake server to actually complete a run and that
/// changes the dialog's layout enough to disturb the layout assertions there.
void main() {
  late Directory tempDir;
  late AppState appState;
  late DatasetState dataset;
  late AiTaggerState ai;
  late BatchTagState batch;

  Completer<void>? pause;
  var pauseAfter = 0;
  var replies = 0;

  MockClient fakeServer() => MockClient((request) async {
    if (request.url.path != '/getconfig' && replies++ == pauseAfter) {
      await pause?.future;
    }
    final body = request.url.path == '/getconfig'
        ? {
            'Interrogators': [
              {'ModelName': 'joycaption', 'Category': 'caption'},
            ],
          }
        : {
            'Success': true,
            'ErrorMessage': '',
            'Result': [
              {
                'ModelName': 'joycaption',
                'Tags': [
                  {'Tag': 'A girl smiles.', 'Probability': 1.0},
                ],
              },
            ],
          };
    return http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json'},
    );
  });

  setUp(() async {
    replies = 0;
    pauseAfter = 0;
    pause = null;
    SharedPreferences.setMockInitialValues({});
    appState = AppState(SettingsService());
    await appState.loadSettings();
    dataset = DatasetState();
    ai = AiTaggerState(
      SettingsService(),
      service: AiTaggerService(client: fakeServer()),
    );
    await ai.setModelName('joycaption');
    batch = BatchTagState(
      dataset: dataset,
      ai: ai,
      settings: SettingsService(),
      service: AiTaggerService(client: fakeServer()),
    );
  });

  tearDown(() async {
    batch.dispose();
    ai.dispose();
    dataset.dispose();
    // A test that failed mid-run can still hold the image open on Windows;
    // losing a temp directory is not worth failing the teardown over.
    try {
      await tempDir.delete(recursive: true);
    } on FileSystemException {
      // ignored
    }
  });

  /// Scans a one-image prose dataset. Real file IO never completes inside the
  /// fake-async zone, so it runs outside it.
  Future<void> scanProse(WidgetTester tester) async {
    await tester.runAsync(() async {
      tempDir = await Directory.systemTemp.createTemp('batch_prose_dialog_');
      await File('${tempDir.path}/001.png').writeAsBytes([1, 2, 3]);
      await dataset.scan(
        directoryPath: tempDir.path,
        recursive: false,
        captionExtension: '.ntxt',
        captionFormat: CaptionFormat.prose,
      );
    });
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showBatchTagDialog(
                  context,
                  ai: ai,
                  batch: batch,
                  dataset: dataset,
                  appState: appState,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// Start and finish in the real I/O zone. Only render the summary after
  /// the batch has finished its last write and published the final counts.
  Future<bool> runToCompletion(WidgetTester tester) async {
    final completed = await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Start'));
      await batch.whenIdle.timeout(const Duration(seconds: 10));
      return true;
    });
    // runAsync has already recorded the original error on failure. Don't
    // wait on a spinning progress indicator or add unrelated assertions.
    if (completed != true) return false;
    await tester.pumpAndSettle();
    return true;
  }

  for (final processed in [0, 1]) {
    testWidgets('background rescan interrupts a batch after $processed files', (
      tester,
    ) async {
      await scanProse(tester);
      Future<void> rescan() async {
        await dataset.scan(
          directoryPath: tempDir.path,
          recursive: false,
          captionExtension: '.ntxt',
          captionFormat: CaptionFormat.prose,
        );
      }

      await tester.runAsync(() async {
        await File('${tempDir.path}/002.png').writeAsBytes([1, 2, 3]);
        await rescan();
      });
      pauseAfter = processed;
      await open(tester);
      final paused = await tester.runAsync(() async {
        pause = Completer<void>();
        await tester.tap(find.widgetWithText(FilledButton, 'Start'));
        await pumpUntilReal(
          tester,
          () => replies > processed,
          reason: 'interrogation after $processed completed files',
        );
        return true;
      });
      if (paused != true) return;
      expect(replies, processed + 1);
      await tester.tap(find.text('Run in background'));
      await tester.pumpAndSettle();
      await tester.runAsync(rescan);
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Run in background'), findsOneWidget);
      final completed = await tester.runAsync(() async {
        pause!.complete();
        await batch.whenIdle.timeout(const Duration(seconds: 10));
        return true;
      });
      if (completed != true) return;
      await tester.pumpAndSettle();
      expect(batch.running, isFalse);
      expect(batch.completed, processed);
      expect(batch.changed, processed);
      expect(
        find.text('Batch interrupted by a dataset rescan'),
        findsOneWidget,
      );
      expect(find.text('Batch AI description finished'), findsNothing);
      expect(
        find.textContaining('Use undo in the top bar'),
        processed == 0 ? findsNothing : findsOneWidget,
      );
    });
  }

  testWidgets('failed editor flush is shown instead of a success summary', (
    tester,
  ) async {
    batch.beforeMutate = () async => false;
    await scanProse(tester);
    await open(tester);
    if (!await runToCompletion(tester)) return;

    expect(find.text('Save failed'), findsOneWidget);
    expect(find.text('Batch AI description finished'), findsNothing);
    expect(batch.completed, 0);
  });

  testWidgets('a finished description run is reported as one', (tester) async {
    // The tag-only mode the state coerces away: the run appends descriptions,
    // so the summary must not claim it only recognized and cached them.
    await batch.setMode(BatchTagMode.recognizeOnly);
    await scanProse(tester);
    await open(tester);
    if (!await runToCompletion(tester)) return;

    expect(batch.changed, 1);
    expect(batch.failed, 0);

    expect(find.text('Batch AI description finished'), findsOneWidget);
    expect(find.textContaining('recognized'), findsNothing);
    expect(find.textContaining('Compare mode is on'), findsNothing);
    // A run that rewrote captions has to say it can be undone.
    expect(find.textContaining('Use undo in the top bar'), findsOneWidget);
  });

  testWidgets('the caption is written and the compare view stays shut', (
    tester,
  ) async {
    await batch.setMode(BatchTagMode.recognizeOnly);
    await scanProse(tester);
    await open(tester);
    if (!await runToCompletion(tester)) return;

    expect(ai.compareMode, isFalse);
    await tester.runAsync(() async {
      expect(
        await File('${tempDir.path}/001.ntxt').readAsString(),
        'A girl smiles.',
      );
    });
  });
}
