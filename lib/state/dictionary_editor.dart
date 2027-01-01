import '../models/tag_dictionary.dart';
import '../models/tag_translation.dart';
import '../services/danbooru_api.dart';
import '../services/tag_dictionary_service.dart';
import '../services/tag_translation_service.dart';
import '../utils/tag_text.dart';
import 'dictionary_browser.dart';

/// Local edits to the shared tag catalog and the current language's glossary.
/// Removing a custom tag and clearing its translation are separate decisions.
class DictionaryEditor {
  DictionaryEditor(this._dictionary, this._glossary, this.scope);

  final TagDictionaryService _dictionary;
  final TagTranslationService _glossary;
  final TagDictionaryScope scope;

  Future<void> saveTranslation(
    String tag,
    String text,
    String? note,
    TagTranslationSource source,
  ) async {
    final trimmed = text.trim();
    // An empty field is "nothing to save", not "delete it". Deleting used to
    // ride on this, which meant a select-all-and-type that ended up empty
    // silently dropped a translation; it is now its own confirmed action.
    if (trimmed.isEmpty) return;
    await _glossary.upsert(
      TagTranslation(
        tag: tag,
        text: trimmed,
        note: note == null || note.trim().isEmpty ? null : note.trim(),
        // The form decides: text taken verbatim from danbooru is recorded as
        // danbooru's, anything typed over it becomes the user's own.
        source: source,
      ),
    );
  }

  /// Appends entries to the user's dictionary additions. The service takes the
  /// whole list, so every caller has to hand back what is already there.
  Future<void> _appendCustom(Iterable<TagDictionaryEntry> entries) {
    final dictionary = _dictionary;
    return dictionary.setCustomEntries([
      ...dictionary.customEntries,
      ...entries,
    ]);
  }

  /// Adds a tag danbooru knows but this dictionary does not, with danbooru's
  /// own category and post count. Turns a lookup into a completable tag.
  Future<void> addFromDanbooru(DanbooruTagInfo info) async {
    await _appendCustom([
      TagDictionaryEntry(
        name: info.name,
        category: info.category ?? TagCategory.general,
        postCount: info.postCount,
        aliases: info.otherNames,
      ),
    ]);
  }

  Future<bool> addCustomTag(TagDictionaryEntry entry, String gloss) async {
    if (_dictionary.lookup(entry.name) != null) return false;
    // Started together, not one after the other: the dictionary and the
    // glossary are separate stores with nothing to say to each other, and
    // sequencing them would leave the translation waiting on a disk write it
    // does not depend on.
    await Future.wait([
      _appendCustom([entry]),
      if (gloss.trim().isNotEmpty)
        saveTranslation(entry.name, gloss, null, TagTranslationSource.manual),
    ]);

    return true;
  }

  /// Takes tags the dataset uses into the dictionary in one write, so a
  /// freshly opened folder stops rendering half its vocabulary as unknown.
  Future<int> collectMissing(Iterable<String> tags) async {
    final entries = [
      for (final tag in tags)
        TagDictionaryEntry(
          name: danbooruTagName(tag),
          category: TagCategory.general,
          // The dataset's own count: not a danbooru popularity, but the only
          // honest ranking signal these entries have.
          postCount: scope.usageOf(tag) ?? 0,
        ),
    ];
    if (entries.isEmpty) return 0;
    await _appendCustom(entries);

    return entries.length;
  }

  Future<void> removeCustomTag(String tag) async {
    final key = tagLookupKey(tag);
    final dictionary = _dictionary;
    await dictionary.setCustomEntries([
      for (final entry in dictionary.customEntries)
        if (tagLookupKey(entry.name) != key) entry,
    ]);
  }
}
