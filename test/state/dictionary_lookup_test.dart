import 'dart:async';
import 'dart:io';

import 'package:dataset_training_tool/services/danbooru_api.dart';
import 'package:dataset_training_tool/services/danbooru_meta_service.dart';
import 'package:dataset_training_tool/services/tag_dictionary_service.dart';
import 'package:dataset_training_tool/services/tag_translation_service.dart';
import 'package:dataset_training_tool/state/dictionary_lookup.dart';
import 'package:flutter_test/flutter_test.dart';

class _ControlledApi extends DanbooruApi {
  final calls = <String>[];
  final response = Completer<DanbooruTagInfo>();

  @override
  Future<DanbooruTagInfo> fetch(String input) {
    calls.add(input);
    return response.future;
  }
}

void main() {
  late Directory temp;
  late _ControlledApi api;
  late DanbooruMetaService meta;
  late TagDictionaryService catalog;
  late TagTranslationService glossary;
  late DictionaryLookup lookup;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('dictionary_lookup_');
    api = _ControlledApi();
    meta = DanbooruMetaService(storageDirectory: () async => temp);
    catalog = TagDictionaryService(storageDirectory: () async => temp);
    glossary = TagTranslationService(storageDirectory: () async => temp);
    lookup = DictionaryLookup(
      api,
      meta,
      catalog,
      glossary,
      batchDelay: Duration.zero,
    );
  });
  tearDown(() async {
    meta.dispose();
    catalog.dispose();
    glossary.dispose();
    await temp.delete(recursive: true);
  });

  test(
    'cancel finishes the current tag, rejects overlap and permits restart',
    () async {
      addTearDown(lookup.dispose);
      final run = lookup.runBatch(['first_alias', 'second']);
      await lookup.runBatch(['overlap']);
      expect(lookup.current, 'first_alias');
      lookup.cancel();
      api.response.complete(const DanbooruTagInfo(name: 'first'));
      await run;
      expect(api.calls, ['first_alias']);
      expect(lookup.done, 1);
      expect(lookup.markedMissing, 1);
      expect(meta.isMissing('first alias'), isTrue);
      expect(lookup.finished, isTrue);
      await lookup.runBatch(['second']);
      expect(api.calls, ['first_alias', 'second']);
      expect(lookup.total, 1);
      expect(lookup.markedMissing, 1);
    },
  );

  test(
    'disposal during a lookup suppresses persistence and late progress',
    () async {
      var notifications = 0;
      lookup.addListener(() => notifications++);
      final run = lookup.runBatch(['first', 'second']);
      expect(lookup.running, isTrue);
      final before = notifications;
      lookup.dispose();
      api.response.complete(
        const DanbooruTagInfo(name: 'first', knownToDanbooru: true),
      );
      await run;
      expect(api.calls, ['first']);
      expect(meta.count, 0);
      expect(notifications, before);
    },
  );

  test('a rate limit ends the batch before it reaches the next tag', () async {
    addTearDown(lookup.dispose);
    final run = lookup.runBatch(['first', 'second']);
    api.response.completeError(
      DanbooruApiException('retry later', retryLater: true),
    );
    await run;
    expect(lookup.running, isFalse);
    expect(lookup.error, 'retry later');
    expect(lookup.failed, 1);
    expect(api.calls, ['first']);
    expect(meta.count, 0);
  });
}
