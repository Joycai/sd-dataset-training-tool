import 'dart:convert';
import 'dart:io';

import 'package:dataset_training_tool/services/ai_tagger_service.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/state/ai_tagger_state.dart';
import 'package:dataset_training_tool/state/batch_tag_state.dart';
import 'package:dataset_training_tool/state/dataset_state.dart';
import 'package:dataset_training_tool/state/tag_ops.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'only verified threshold misses may overwrite existing tags with an empty response',
    () async {
      SharedPreferences.setMockInitialValues({});
      final dir = await Directory.systemTemp.createTemp('batch_empty');
      addTearDown(() => dir.delete(recursive: true));
      final dataset = DatasetState();
      addTearDown(dataset.dispose);
      final ai = AiTaggerState(SettingsService());
      addTearDown(ai.dispose);
      await ai.setModelName('wd');
      final image = await File('${dir.path}/a.png').writeAsBytes([1, 2, 3]);
      final caption = await File('${dir.path}/a.txt').writeAsString('old');
      await dataset.scan(
        directoryPath: dir.path,
        recursive: false,
        captionExtension: '.txt',
      );
      final ops = <TagOperation>[];
      const verified = {
        'ModelName': 'wd',
        'Tags': [],
        'FilteredByThreshold': true,
      };
      var results = <Object?>[];
      final client = MockClient(
        (request) async => http.Response(
          jsonEncode({'Success': true, 'Result': results}),
          200,
        ),
      );
      final batch = BatchTagState(
        dataset: dataset,
        ai: ai,
        settings: SettingsService(),
        service: AiTaggerService(client: client),
        onOperation: ops.add,
      );
      addTearDown(batch.dispose);
      await batch.setMode(BatchTagMode.overwrite);
      Future<void> run() async {
        await batch.run(files: [image], operationLabel: 'overwrite');
      }

      for (final response in <List<Object?>>[
        [
          {'ModelName': 'wd', 'Tags': []},
        ],
        [
          {...verified, 'ModelName': 'other'},
        ],
        [verified, null],
        [verified, verified],
        [
          {'Tags': [], 'FilteredByThreshold': true},
        ],
      ]) {
        results = response;
        await run();
        expect(await caption.readAsString(), 'old', reason: '$response');
        expect(batch.failed, 1);
        expect(batch.changed, 0);
        expect(dataset.tagsOf(image.path), ['old']);
        expect(ops, isEmpty);
      }

      results = [verified];
      await run();
      expect(batch.failed, 0);
      expect(batch.changed, 1);
      expect(await caption.readAsString(), '');
      expect(ops.single.edits.single.before, 'old');
    },
  );
}
