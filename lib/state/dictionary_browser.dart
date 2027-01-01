import 'package:flutter/foundation.dart';

import '../models/tag_dictionary.dart';
import '../models/tag_translation.dart';
import '../services/tag_dictionary_service.dart';
import '../services/tag_translation_service.dart';
import '../utils/tag_text.dart';
import 'dataset_state.dart';

/// What the dictionary knows about the workbench it was opened from.
///
/// A snapshot, not a live view: the manager is modal, so nothing behind it can
/// move while it is up, and taking a copy is what lets the same dialog open
/// from settings — where the dataset providers are not in scope at all — with
/// the dataset-shaped affordances simply absent instead of broken.
class TagDictionaryScope {
  const TagDictionaryScope({
    this.datasetTags = const [],
    this.datasetUsage = const {},
    this.imageCount = 0,
  });

  /// Every tag in the dataset, busiest first, in the dataset's own spelling.
  ///
  /// Kept beside [datasetUsage] rather than derived from its keys: those are
  /// folded through [tagLookupKey], which lower-cases and turns underscores
  /// into spaces. Rendering a chip from one would show the user a tag their
  /// captions do not contain.
  final List<String> datasetTags;

  /// [tagLookupKey] of every tag in the dataset to how many images carry it.
  final Map<String, int> datasetUsage;

  /// Images in the active scope; the denominator of the usage bar.
  final int imageCount;

  bool get hasDataset => datasetTags.isNotEmpty;

  int? usageOf(String tag) => datasetUsage[tagLookupKey(tag)];
}

/// Snapshots the workbench state the dictionary can make use of.
TagDictionaryScope tagDictionaryScope({DatasetState? dataset}) {
  if (dataset == null) return const TagDictionaryScope();
  final tags = dataset.datasetTags;
  return TagDictionaryScope(
    datasetTags: [for (final entry in tags) entry.tag],
    datasetUsage: {
      for (final entry in tags) tagLookupKey(entry.tag): entry.count,
    },
    imageCount: dataset.totalCount,
  );
}

/// How many dictionary hits the search lists. Well past what fits on screen —
/// the list scrolls — but bounded, because a two-letter query matches
/// thousands and every row builds a translation lookup.
const _searchLimit = 80;

/// Which view of the candidate set the left column is showing.
enum DictionaryFilter { all, untranslated, custom }

/// One row of the manager's list.
class DictionaryRow {
  const DictionaryRow({
    required this.tag,
    this.category,
    this.custom = false,
    this.translation,
    this.orphan = false,
    this.postCount = 0,
    this.datasetUsage,
  });

  final String tag;

  /// Null when nothing in the dictionary claims this tag.
  final TagCategory? category;

  /// A tag the user added to the dictionary by hand.
  final bool custom;

  final TagTranslation? translation;

  /// Known to neither the dictionary nor the user's additions.
  final bool orphan;

  final int postCount;

  /// How many images in the open dataset carry the tag; null when there is no
  /// dataset behind this dialog, or the dataset does not use the tag.
  final int? datasetUsage;
}

/// Materializes dictionary queries for one immutable dataset snapshot.
/// Only catalog and glossary edits invalidate rows. Metadata-only updates
/// change the pending batch count without changing the result list.
class DictionaryBrowser extends ChangeNotifier {
  DictionaryBrowser(this.scope, this._dictionary, this._glossary) {
    _dictionary.addListener(_invalidate);
    _glossary.addListener(_invalidate);
  }

  final TagDictionaryScope scope;
  final TagDictionaryService _dictionary;
  final TagTranslationService _glossary;

  void _invalidate() {
    _rowsCache = null;
    _missingCache = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _dictionary.removeListener(_invalidate);
    _glossary.removeListener(_invalidate);
    super.dispose();
  }

  // Keyed on the entry list's identity — the service reassigns it on every
  // change — because [isCustom] used to rebuild this whole set to answer a
  // single membership test, once per build of the right pane.
  Set<String>? _customKeysCache;
  List<TagDictionaryEntry>? _customKeysSource;

  /// [tagLookupKey] of every tag the user added by hand.
  Set<String> get _customKeys {
    final entries = _dictionary.customEntries;
    if (!identical(entries, _customKeysSource)) {
      _customKeysSource = entries;
      _customKeysCache = {
        for (final entry in entries) tagLookupKey(entry.name),
      };
    }
    return _customKeysCache!;
  }

  bool isCustom(String tag) => _customKeys.contains(tagLookupKey(tag));

  /// One row for [tag], however it was reached. [custom] is passed in because
  /// callers that already hold the custom key set must not rebuild it per row.
  DictionaryRow _rowFor(String tag, {required bool custom}) {
    final hit = _dictionary.lookup(tag);
    return DictionaryRow(
      tag: tag,
      category: hit?.category,
      custom: custom,
      translation: _glossary.lookup(tag),
      postCount: hit?.postCount ?? 0,
      datasetUsage: scope.usageOf(tag),
      // Translated or used, but the dictionary has never heard of it — a tag
      // read out of a dataset, or one whose spelling has since changed.
      // Flagged rather than hidden: an unreachable entry is exactly the kind
      // of thing that needs finding. Only once the dictionary is actually
      // loaded, or a cold start would brand every entry unknown.
      orphan: _dictionary.isReady && hit == null && !custom,
    );
  }

  // Row-set memo: build() used to recompute every row (a lookup-key fold, two
  // service lookups and a usage read per dataset tag) on each rebuild — twice
  // when the batch pane was open — and every keystroke rebuilds. The key
  // covers all local inputs; service notifications invalidate the cache.
  List<DictionaryRow>? _rowsCache;
  (bool, DictionaryFilter, String)? _rowsCacheKey;
  List<DictionaryRow> rows({
    required bool datasetOnly,
    required DictionaryFilter filter,
    required String query,
  }) {
    final trimmed = query.trim();
    final key = (datasetOnly, filter, trimmed);
    if (_rowsCache != null && key == _rowsCacheKey) return _rowsCache!;
    final rows = _computeRows(datasetOnly, filter, trimmed);
    _rowsCacheKey = key;
    return _rowsCache = rows;
  }

  List<DictionaryRow> _computeRows(
    bool datasetOnly,
    DictionaryFilter filter,
    String query,
  ) {
    final custom = _customKeys;

    /// Whether [row] survives the search box. Name *and* gloss, so a tag can
    /// be found by its translation as readily as by its name.
    bool matches(DictionaryRow row) {
      if (query.isEmpty) return true;
      final needle = query.toLowerCase();
      return row.tag.toLowerCase().contains(needle) ||
          (row.translation?.text.toLowerCase().contains(needle) ?? false) ||
          (row.translation?.note?.toLowerCase().contains(needle) ?? false);
    }

    /// Which of the candidates the segments keep. Applied to every path, so
    /// the three views mean the same thing whichever set they narrow.
    bool keeps(DictionaryRow row) => switch (filter) {
      DictionaryFilter.all => true,
      DictionaryFilter.untranslated => row.translation == null,
      DictionaryFilter.custom => row.custom,
    };

    List<DictionaryRow> fromNames(Iterable<String> names, {bool sort = false}) {
      final seen = <String>{};
      final rows = [
        for (final name in names)
          if (seen.add(tagLookupKey(name)))
            _rowFor(name, custom: custom.contains(tagLookupKey(name))),
      ].where(matches).where(keeps).toList();
      if (sort) rows.sort((a, b) => a.tag.compareTo(b.tag));
      return rows;
    }

    // Busiest first — the dataset index is already in that order, and the tag
    // on four hundred images is the one whose missing gloss actually costs
    // something.
    if (datasetOnly) return fromNames(scope.datasetTags);

    switch (filter) {
      case DictionaryFilter.custom:
        return fromNames([
          for (final entry in _dictionary.customEntries) entry.name,
        ], sort: true);
      case DictionaryFilter.untranslated:
        // The user's own additions first, then the dataset. Never the whole
        // dictionary — a hundred thousand untranslated tags is not a to-do
        // list, and the dataset is the only bounded set that means anything.
        return fromNames([
          for (final entry in _dictionary.customEntries) entry.name,
          ...scope.datasetTags,
        ]);
      case DictionaryFilter.all:
        return _allRows(query, custom);
    }
  }

  /// The "everything" view: what the user has actually touched when the search
  /// box is empty, the whole dictionary when it is not.
  List<DictionaryRow> _allRows(String query, Set<String> custom) {
    final seen = <String>{};
    final rows = <DictionaryRow>[];

    if (query.isEmpty) {
      for (final entry in _dictionary.customEntries) {
        if (!seen.add(tagLookupKey(entry.name))) continue;
        rows.add(_rowFor(entry.name, custom: true));
      }
      // Custom entries went out above and `seen` skips them, so nothing left
      // here can be one.
      for (final entry in _glossary.entries) {
        if (!seen.add(tagLookupKey(entry.tag))) continue;
        rows.add(_rowFor(entry.tag, custom: false));
      }
      return rows;
    }

    for (final hit in _dictionary.search(query, limit: _searchLimit)) {
      if (!seen.add(tagLookupKey(hit.name))) continue;
      rows.add(_rowFor(hit.name, custom: hit.isCustom));
    }
    // Then the glossary, matched on the translation itself — the direction the
    // dictionary cannot answer, and the reason to keep one.
    final needle = query.toLowerCase();
    for (final entry in _glossary.entries) {
      if (!entry.text.toLowerCase().contains(needle) &&
          !(entry.note?.toLowerCase().contains(needle) ?? false)) {
        continue;
      }
      final key = tagLookupKey(entry.tag);
      if (!seen.add(key)) continue;
      rows.add(_rowFor(entry.tag, custom: custom.contains(key)));
    }
    return rows;
  }

  List<({String tag, int count})>? _missingCache;

  /// Dataset tags the dictionary has never heard of, busiest first. The one
  /// list that is worth putting in front of the user unprompted: these tags
  /// render untranslated everywhere and never reach the completion list.
  List<({String tag, int count})> missingTags() {
    if (!_dictionary.isReady) return const [];
    return _missingCache ??= [
      for (final tag in scope.datasetTags)
        if (_dictionary.lookup(tag) == null)
          (tag: tag, count: scope.usageOf(tag) ?? 0),
    ];
  }
}
