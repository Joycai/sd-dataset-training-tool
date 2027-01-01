import 'dart:io';

import 'package:dataset_training_tool/models/tag_dictionary.dart';
import 'package:dataset_training_tool/models/tag_translation.dart';
import 'package:dataset_training_tool/services/tag_dictionary_service.dart';
import 'package:dataset_training_tool/services/tag_translation_service.dart';
import 'package:dataset_training_tool/state/dictionary_browser.dart';
import 'package:dataset_training_tool/state/dictionary_editor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const scope = TagDictionaryScope(
    datasetTags: ['long hair', 'winter_coat'],
    datasetUsage: {'long hair': 5, 'winter coat': 2},
    imageCount: 5,
  );
  late Directory temp;
  late TagDictionaryService catalog;
  late TagTranslationService glossary;
  late DictionaryBrowser browser;
  late DictionaryEditor editor;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('dictionary_browser_');
    catalog = TagDictionaryService(storageDirectory: () async => temp);
    glossary = TagTranslationService(storageDirectory: () async => temp);
    await catalog.loadCsv('long_hair,0,3000000,\n', full: true);
    await glossary.load('zh');
    browser = DictionaryBrowser(scope, catalog, glossary);
    editor = DictionaryEditor(catalog, glossary, scope);
  });

  tearDown(() async {
    browser.dispose();
    glossary.dispose();
    catalog.dispose();
    await temp.delete(recursive: true);
  });

  test(
    'a collected dataset tag invalidates cached misses and keeps usage',
    () async {
      List<DictionaryRow> results() => browser.rows(
        datasetOnly: true,
        filter: DictionaryFilter.all,
        query: '',
      );
      final first = results();
      expect(results(), same(first));
      expect(first.last.orphan, isTrue);
      expect(browser.missingTags(), [(tag: 'winter_coat', count: 2)]);
      await editor.collectMissing(['winter_coat']);
      expect(browser.missingTags(), isEmpty);
      expect(results().last.orphan, isFalse);
      expect(results().last.postCount, 2);
      expect(browser.isCustom('winter coat'), isTrue);
      await editor.removeCustomTag('winter coat');
      expect(browser.isCustom('winter_coat'), isFalse);
      expect(results().last.orphan, isTrue);
    },
  );

  test(
    'changing the glossary invalidates note search and untranslated rows',
    () async {
      List<DictionaryRow> notes() => browser.rows(
        datasetOnly: false,
        filter: DictionaryFilter.all,
        query: ' winter note ',
      );
      expect(notes(), isEmpty);
      await editor.saveTranslation(
        'winter_coat',
        ' 冬衣 ',
        ' Winter note ',
        TagTranslationSource.llm,
      );
      expect(notes().single.translation?.text, '冬衣');
      expect(notes().single.translation?.source, TagTranslationSource.llm);
      expect(
        browser
            .rows(
              datasetOnly: true,
              filter: DictionaryFilter.untranslated,
              query: '',
            )
            .single
            .tag,
        'long hair',
      );
      await glossary.remove(['winter_coat']);
      expect(notes(), isEmpty);
    },
  );

  test(
    'duplicate and blank edits preserve the original translation and aliases',
    () async {
      const entry = TagDictionaryEntry(
        name: 'winter_coat',
        category: TagCategory.general,
        aliases: ['coat'],
      );
      expect(await editor.addCustomTag(entry, '冬衣'), isTrue);
      expect(await editor.addCustomTag(entry, '覆盖'), isFalse);
      await editor.saveTranslation(
        'winter_coat',
        ' ',
        '',
        TagTranslationSource.llm,
      );
      expect(catalog.customEntries.single.aliases, ['coat']);
      expect(glossary.lookup('winter coat')?.text, '冬衣');
      await editor.removeCustomTag('winter_coat');
      expect(glossary.lookup('winter coat')?.text, '冬衣');
    },
  );
}
