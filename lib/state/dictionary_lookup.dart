import 'package:flutter/foundation.dart';

import '../models/tag_dictionary.dart';
import '../models/tag_translation.dart';
import '../services/danbooru_api.dart';
import '../services/danbooru_meta_service.dart';
import '../services/tag_dictionary_service.dart';
import '../services/tag_translation_service.dart';
import '../utils/tag_text.dart';

/// Owns the lookup session, not the application services it writes to.
/// Cancelling a batch finishes the current tag. Disposing the session drops
/// late replies before they can be recorded or schedule another request.
class DictionaryLookup extends ChangeNotifier {
  DictionaryLookup(
    this._api,
    this._meta,
    this._dictionary,
    this._glossary, {
    Duration? batchDelay,
  }) : _delay = batchDelay ?? _defaultBatchDelay;
  final DanbooruApi _api;
  final DanbooruMetaService _meta;
  final TagDictionaryService _dictionary;
  final TagTranslationService _glossary;
  final Duration _delay;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// What danbooru said about each tag looked up in this session, keyed by
  /// [tagLookupKey]. Cached for the lifetime of the dialog only: it is a
  /// reference the user is reading off, not data this app owns, and re-fetching
  /// on the next open is one request.
  final Map<String, DanbooruTagInfo> _fetched = {};

  DanbooruTagInfo? infoFor(String tag) =>
      _fetched[tagLookupKey(tag)] ?? _meta.lookup(tag);

  Future<DanbooruTagInfo?> fetch(String query, {String? queriedAs}) async {
    if (_disposed) return null;
    final info = await _api.fetch(query);
    if (_disposed) return null;
    await _meta.record(
      info,
      queriedAs: queriedAs ?? DanbooruApi.parseQuery(query),
    );
    if (_disposed) return null;
    _fetched[tagLookupKey(info.name)] = info;
    return info;
  }

  /// Writes what danbooru answered into the tag's own entry: `other_names`
  /// join the aliases of a hand-added entry, and the wiki excerpt becomes the
  /// translation's note when that note is empty. Nothing the user typed is
  /// ever overwritten — additive on aliases, fill-only on the note.
  Future<void> apply(String tag, DanbooruTagInfo info) async {
    if (_disposed || !info.knownToDanbooru) return;
    final dictionary = _dictionary;

    // Aliases can only be *persisted* on the user's own entries — the
    // dictionary CSV is replaced wholesale on refresh, and setCustomEntries
    // would drop a shadow copy of a tag the dictionary covers rather than
    // keep it. For dictionary tags the recorded `other_names` still render on
    // the entry; they just live in the danbooru record instead.
    final key = tagLookupKey(tag);
    final at = dictionary.customEntries.indexWhere(
      (e) => tagLookupKey(e.name) == key,
    );
    if (at >= 0 && !dictionary.coveredByDictionary(tag)) {
      final entry = dictionary.customEntries[at];
      final seen = {
        tagLookupKey(entry.name),
        for (final alias in entry.aliases) tagLookupKey(alias),
      };
      final gained = [
        for (final name in info.otherNames)
          if (seen.add(tagLookupKey(name))) name,
      ];
      final category = info.category ?? entry.category;
      // Danbooru's own count replaces a collected entry's dataset-usage
      // stand-in — same rule as adding a fetched tag outright.
      final postCount = info.postCount > 0 ? info.postCount : entry.postCount;
      if (gained.isNotEmpty ||
          category != entry.category ||
          postCount != entry.postCount) {
        await dictionary.setCustomEntries([
          for (final e in dictionary.customEntries)
            if (identical(e, entry))
              TagDictionaryEntry(
                name: entry.name,
                category: category,
                postCount: postCount,
                aliases: [...entry.aliases, ...gained],
                autocomplete: entry.autocomplete,
              )
            else
              e,
        ]);
      }
    }

    if (_disposed) return;
    final translation = _glossary.lookup(tag);
    if (translation != null &&
        translation.note == null &&
        info.wikiExcerpt != null) {
      await _glossary.upsert(
        TagTranslation(
          tag: translation.tag,
          text: translation.text,
          note: info.wikiExcerpt,
          // The note came from danbooru but the translation did not; its
          // provenance is the *translation's*, which must not change under a
          // "clear AI translations" sweep because a note was filled in.
          source: translation.source,
        ),
      );
    }
  }

  /// The pause between requests. Danbooru asks callers to go easy, and a
  /// batch is the one place this app could fail to.
  static const _defaultBatchDelay = Duration(milliseconds: 600);

  bool _batchRunning = false;
  bool _batchCancelled = false;
  int _batchDone = 0;
  int _batchTotal = 0;
  String? _batchCurrent;
  int _batchUpdated = 0;
  int _batchMarkedMissing = 0;
  int _batchFailed = 0;

  /// Why the run stopped early; null when it ran to the end.
  String? _batchError;

  /// Set once a run has ended, so the pane shows its summary rather than the
  /// candidate counts of the *next* run.
  bool _batchFinished = false;

  bool get running => _batchRunning;
  bool get finished => _batchFinished;
  int get done => _batchDone;
  int get total => _batchTotal;
  String? get current => _batchCurrent;
  int get updated => _batchUpdated;
  int get markedMissing => _batchMarkedMissing;
  int get failed => _batchFailed;
  String? get error => _batchError;

  void cancel() => _batchCancelled = true;
  void dismissSummary() => _batchFinished = false;

  Future<void> runBatch(List<String> tags) async {
    if (_disposed || _batchRunning || tags.isEmpty) return;
    _batchRunning = true;
    _batchCancelled = false;
    _batchDone = 0;
    _batchTotal = tags.length;
    _batchCurrent = null;
    _batchUpdated = 0;
    _batchMarkedMissing = 0;
    _batchFailed = 0;
    _batchError = null;
    _batchFinished = false;

    try {
      var failuresInARow = 0;
      for (final tag in tags) {
        if (_disposed || _batchCancelled) break;
        _batchCurrent = tag;
        notifyListeners();
        try {
          final info = await fetch(tag, queriedAs: tag);
          if (info == null || _disposed) return;
          if (info.knownToDanbooru) {
            await apply(tag, info);
            _batchUpdated++;
          } else {
            _batchMarkedMissing++;
          }
          failuresInARow = 0;
        } on DanbooruApiException catch (e) {
          _batchFailed++;
          // Rate limiting means every further request digs the hole deeper;
          // three failures in a row means the network itself is the problem.
          if (e.retryLater || ++failuresInARow >= 3) {
            _batchError = e.message;
            break;
          }
        }

        if (_disposed) return;
        _batchDone++;
        notifyListeners();
        if (_batchCancelled) break;
        await Future<void>.delayed(_delay);
      }
    } finally {
      _batchRunning = false;
      _batchCurrent = null;
      _batchFinished = true;
      if (!_disposed) notifyListeners();
    }
  }
}
