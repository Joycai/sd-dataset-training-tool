import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/caption_type.dart';
import '../models/tag_filter.dart';
import '../services/dataset_store.dart';
import '../utils/tag_text.dart';

class HistoryOutsideScope implements Exception {
  const HistoryOutsideScope();
  @override
  String toString() =>
      'Operation outside the selected folder. Select all folders and retry.';
}

enum CaptionFilter { all, untagged, tagged }

/// A tag that appears somewhere in the dataset and how many images carry it.
class DatasetTag {
  const DatasetTag(this.tag, this.count);

  final String tag;
  final int count;
}

/// One directory of the dataset that directly holds images.
class DatasetSubdirectory {
  const DatasetSubdirectory(this.path, this.count);

  /// Path relative to the dataset root, `/`-separated. The empty string is
  /// the root directory itself.
  final String path;

  /// Images sitting directly in this directory.
  final int count;

  bool get isRoot => path.isEmpty;
}

/// Scans a dataset directory and tracks per-image caption status and tags,
/// the search/filter state of the assets panel, and the current selection.
class DatasetState extends ChangeNotifier {
  DatasetState({this.store = const DatasetStore()});

  /// Where the dataset's files are read and written. The collaborators that
  /// act on this dataset ([TagOps], the batch tagger, the assistant's tools)
  /// use this same store.
  final DatasetStore store;

  List<File> _files = [];
  // Path index over _files: [selectedFile] is read from per-row builders, so
  // it must not scan the list. Rebuilt wherever _files is assigned.
  Map<String, File> _fileByPath = {};
  // Different image extensions can share the same sidecar.
  final _imagesByCaption = <String, List<String>>{};
  final Map<String, bool> _hasCaption = {};
  final Map<String, List<String>> _tagsByPath = {};
  // Set mirror of _tagsByPath for O(1) lookups in the filter evaluation.
  final Map<String, Set<String>> _tagSetsByPath = {};
  // Image path -> its directory relative to the dataset root, computed once
  // per scan so the scope check is a map lookup rather than path arithmetic.
  Map<String, String> _dirByPath = {};
  String? _rootPath;
  List<DatasetSubdirectory> _subdirectories = const [];
  String? _activeSubdirectory;
  List<File>? _scopedCache;
  List<DatasetTag>? _tagCountsCache;
  // Derived-list caches: several panels read these getters in every build,
  // so they are computed once per state change instead of once per read.
  List<File>? _visibleCache;
  Map<String, int>? _visibleIndexByPath;
  int? _taggedCountCache;
  String _captionExtension = '.txt';
  CaptionFormat _captionFormat = CaptionFormat.tags;
  bool _isLoading = false;
  String? _error;
  String _query = '';
  CaptionFilter _filter = CaptionFilter.all;
  TagFilterGroup _tagFilterExpr = TagFilterGroup.create(TagFilterOp.and);
  String? _selectedPath;
  int _scanGeneration = 0;

  bool get isLoading => _isLoading;
  String? get error => _error;
  String get query => _query;
  CaptionFilter get filter => _filter;

  /// The gallery's boolean tag filter. The root group always exists; an
  /// empty root means the filter is off.
  TagFilterGroup get tagFilterExpression => _tagFilterExpr;
  bool get tagFilterActive => !_tagFilterExpr.isEmpty;

  /// Every image of the last scan, ignoring the active subdirectory. Almost
  /// nothing wants this — see [scopedFiles].
  List<File> get allFiles => _files;

  // --- Subdirectory scope ------------------------------------------------
  //
  // A dataset is often split into per-concept folders (`10_char`, `20_style`
  // …). Picking one narrows the navigator *and* every sweep that follows —
  // the tag index, the batch rewrites, the AI runs and the agent tools all
  // read [scopedFiles], so "everywhere" always means "everywhere in what the
  // navigator is showing you".

  /// The directory of the last scan, or null when nothing is open.
  String? get rootPath => _rootPath;

  /// Changes when a scan starts, including rescans of the same directory.
  int get generation => _scanGeneration;

  String get scopeIdentity =>
      '$generation|$_rootPath|$_activeSubdirectory|'
      '$_captionExtension|${_captionFormat.name}';

  /// Directories holding images, root first then alphabetical.
  List<DatasetSubdirectory> get subdirectories => _subdirectories;

  /// Whether the scan found images in more than one directory — i.e. whether
  /// there is anything to switch between.
  bool get hasSubdirectories => _subdirectories.length > 1;

  /// The directory every operation is restricted to (relative to the root,
  /// `''` = the root directory itself), or null for the whole dataset.
  String? get activeSubdirectory => _activeSubdirectory;

  /// The images the active subdirectory scope allows. This — not [allFiles] —
  /// is what dataset-wide operations sweep.
  List<File> get scopedFiles => _scopedCache ??= _computeScopedFiles();

  List<File> _computeScopedFiles() {
    final scope = _activeSubdirectory;
    if (scope == null) return _files;
    return _files.where((f) => _dirByPath[f.path] == scope).toList();
  }

  /// A history entry can reference captions or images renamed since a scan.
  /// Compare directories directly instead of looking up the current images.
  bool includesHistoryPath(String path, {String? relativeTo}) {
    final root = relativeTo ?? _rootPath;
    if (root == null || !p.isWithin(root, path)) return false;
    return _activeSubdirectory == null ||
        _relativeDirOf(root, path) == _activeSubdirectory;
  }

  bool _inScope(String imagePath) =>
      _activeSubdirectory == null ||
      _dirByPath[imagePath] == _activeSubdirectory;

  /// Restricts the app to one subdirectory; null (or a directory the current
  /// scan does not have) means the whole dataset.
  void setSubdirectory(String? value) {
    final next = value != null && _subdirectories.any((d) => d.path == value)
        ? value
        : null;
    if (_activeSubdirectory == next) return;
    _activeSubdirectory = next;
    // The selection can now sit outside the scope; leaving it would let the
    // editor keep writing into a file the navigator no longer lists.
    if (_selectedPath != null && !_inScope(_selectedPath!)) {
      _selectedPath = null;
    }
    _scopedCache = null;
    _tagCountsCache = null;
    _invalidateDerived();
    notifyListeners();
  }

  /// Restore an unsaved image and its scope in one notification. A failed
  /// switch to another subdirectory must not leave a hidden selection.
  void restoreSelection(String path, String? previousScope) {
    if (!_fileByPath.containsKey(path)) return;
    if (!_inScope(path)) {
      _activeSubdirectory = _dirByPath[path] == previousScope
          ? previousScope
          : null;
      _scopedCache = null;
      _tagCountsCache = null;
      _invalidateDerived();
    }
    select(path);
  }

  int get totalCount => scopedFiles.length;
  int get taggedCount => _taggedCountCache ??= scopedFiles
      .where((f) => _hasCaption[f.path] == true)
      .length;
  int get untaggedCount => totalCount - taggedCount;

  /// Drops every derived cache; call before notifying after any change to
  /// the files, captions, or filters.
  void _invalidateDerived() {
    _visibleCache = null;
    _visibleIndexByPath = null;
    _taggedCountCache = null;
  }

  /// Every tag in the active scope with its image count, most frequent first
  /// (alphabetical within equal counts). Cached until captions change.
  List<DatasetTag> get datasetTags => _tagCountsCache ??= _computeTagCounts();

  List<DatasetTag> _computeTagCounts() {
    final counts = <String, int>{};
    for (final file in scopedFiles) {
      for (final tag in _tagsByPath[file.path] ?? const <String>[]) {
        counts[tag] = (counts[tag] ?? 0) + 1;
      }
    }
    final list =
        [for (final entry in counts.entries) DatasetTag(entry.key, entry.value)]
          ..sort((a, b) {
            final byCount = b.count.compareTo(a.count);
            if (byCount != 0) return byCount;
            return a.tag.toLowerCase().compareTo(b.tag.toLowerCase());
          });
    return list;
  }

  /// Parsed tags of an image's caption ([] when uncaptioned).
  List<String> tagsOf(String imagePath) => _tagsByPath[imagePath] ?? const [];

  /// Caption extension of the last scan (defaults to `.txt`).
  String get captionExtension => _captionExtension;

  /// The caption format the last scan parsed with. Set alongside
  /// [captionExtension] — the rewrite operations must join caption parts
  /// back in the same grammar the scan split them with (and refuse to when
  /// the format has no tag grammar to join back into, i.e. JSON).
  CaptionFormat get captionFormat => _captionFormat;

  /// Caption file path for an image, using the extension of the last scan.
  String captionPathFor(String imagePath) =>
      captionPathOf(imagePath, _captionExtension);

  /// Files after the subdirectory scope plus search + caption-status + tag
  /// filtering; the grid and the previous/next navigation both operate on
  /// this list.
  List<File> get visibleFiles => _visibleCache ??= _computeVisibleFiles();

  List<File> _computeVisibleFiles() {
    final q = _query.trim().toLowerCase();
    return scopedFiles.where((f) {
      if (q.isNotEmpty && !p.basename(f.path).toLowerCase().contains(q)) {
        return false;
      }
      if (!_tagFilterExpr.isEmpty) {
        // Uncaptioned images have the empty tag set — they match pure
        // exclude filters, same as the old single-tag behavior.
        final tags = _tagSetsByPath[f.path] ?? const <String>{};
        if (!_tagFilterExpr.matches(tags)) return false;
      }
      switch (_filter) {
        case CaptionFilter.all:
          return true;
        case CaptionFilter.tagged:
          return _hasCaption[f.path] == true;
        case CaptionFilter.untagged:
          return _hasCaption[f.path] != true;
      }
    }).toList();
  }

  /// The selected image's path, without the [File] lookup — what the asset
  /// list's row builders compare against.
  String? get selectedPath => _selectedPath;

  File? get selectedFile =>
      _selectedPath == null ? null : _fileByPath[_selectedPath];

  int get selectedVisibleIndex {
    final path = _selectedPath;
    if (path == null) return -1;
    final indexMap = _visibleIndexByPath ??= {
      for (var i = 0; i < visibleFiles.length; i++) visibleFiles[i].path: i,
    };
    return indexMap[path] ?? -1;
  }

  bool hasCaption(String imagePath) => _hasCaption[imagePath] == true;

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    _invalidateDerived();
    notifyListeners();
  }

  void setFilter(CaptionFilter value) {
    if (_filter == value) return;
    _filter = value;
    _invalidateDerived();
    notifyListeners();
  }

  /// Quick path (tag-list context menu): upserts a root-level condition for
  /// [tag]. A root condition on the same tag flips its role instead of
  /// duplicating — with a single tag this is exactly the old replace
  /// behavior; further tags chain with the root operator.
  void setTagFilter(String tag, {required bool exclude}) {
    final existing = _tagFilterExpr.children
        .whereType<TagFilterCondition>()
        .where((c) => c.tag == tag)
        .firstOrNull;
    if (existing != null) {
      if (existing.exclude == exclude) return;
      setTagFilterExpression(filterToggleRole(_tagFilterExpr, existing.id));
      return;
    }
    setTagFilterExpression(
      filterAddTo(
        _tagFilterExpr,
        _tagFilterExpr.id,
        TagFilterCondition.create(tag, exclude: exclude),
      ),
    );
  }

  /// Structural edits from the filter panel push whole new trees.
  void setTagFilterExpression(TagFilterGroup expr) {
    _tagFilterExpr = expr;
    _invalidateDerived();
    notifyListeners();
  }

  /// Drops stale conditions after a tag is deleted from the dataset.
  void removeTagFromFilter(String tag) {
    final refs = filterReferencedTags(_tagFilterExpr);
    if (!refs.included.contains(tag) && !refs.excluded.contains(tag)) return;
    setTagFilterExpression(filterRemoveTag(_tagFilterExpr, tag));
  }

  void clearTagFilter() {
    if (_tagFilterExpr.isEmpty) return;
    setTagFilterExpression(TagFilterGroup.create(TagFilterOp.and));
  }

  void select(String? path) {
    if (_selectedPath == path) return;
    _selectedPath = path;
    notifyListeners();
  }

  /// Moves the selection within [visibleFiles]; selects the first image when
  /// nothing is selected yet. Returns the newly selected file, if any.
  File? selectByOffset(int offset) {
    final visible = visibleFiles;
    if (visible.isEmpty) return null;
    final current = selectedVisibleIndex;
    final next = current < 0
        ? (offset > 0 ? 0 : visible.length - 1)
        : (current + offset).clamp(0, visible.length - 1);
    if (visible[next].path == _selectedPath) return null;
    _selectedPath = visible[next].path;
    notifyListeners();
    return visible[next];
  }

  // A scan invalidates future writes immediately, but it may still be
  // rejected. Keep *completed* writes until we know which index survived.
  // Keying by full caption path keeps independent types separate and lets
  // a later save supersede a pending undo of the same file.
  final _pendingWrites = <String, (String, ValueChanged<Set<String>>?)>{};

  /// The current editor may be showing an old copy while the batch continues.
  void Function(String captionPath, String text)? onCaptionCommitted;

  void queueCaptionWrite(
    String caption,
    String text,
    ValueChanged<Set<String>>? onChanged,
  ) {
    _pendingWrites[caption] = (text, onChanged);
    onCaptionCommitted?.call(caption, text);
  }

  void publishCaptionWrites() {
    if (!_isLoading) _publishPendingWrites();
  }

  void _publishPendingWrites({bool notifyScan = false}) {
    final callbacks = <ValueChanged<Set<String>>, Set<String>>{};
    var changed = false;
    for (final entry in _pendingWrites.entries) {
      final images = _imagesByCaption[entry.key];
      if (images == null) continue;
      final (text, callback) = entry.value;
      for (final image in images) {
        changed = _applyCaptionText(image, text) || changed;
      }
      if (callback != null) (callbacks[callback] ??= {}).addAll(images);
    }
    _pendingWrites.clear();
    if (changed) {
      _tagCountsCache = null;
      _invalidateDerived();
    }
    if (changed || notifyScan) notifyListeners();
    callbacks.forEach((callback, images) => callback(images));
  }

  /// Called after a caption write so the status dot, the filter counts and
  /// the dataset tag index follow the file on disk without a rescan.
  void updateCaptionText(String imagePath, String text) {
    final target = captionPathFor(imagePath);
    if (_isLoading || _pendingWrites.containsKey(target)) {
      _pendingWrites[target] = (text, null);
    }
    if (!_applySharedCaption(imagePath, text)) return;
    _tagCountsCache = null;
    _invalidateDerived();
    notifyListeners();
  }

  /// Batch variant for dataset-wide rewrites: one notification for the whole
  /// operation instead of one rebuild per touched file.
  void updateCaptionTexts(Map<String, String> textByPath) {
    var changed = false;
    textByPath.forEach((path, text) {
      changed = _applySharedCaption(path, text) || changed;
    });
    if (!changed) return;
    _tagCountsCache = null;
    _invalidateDerived();
    notifyListeners();
  }

  bool _applySharedCaption(String imagePath, String text) {
    final paths = _imagesByCaption[captionPathFor(imagePath)] ?? [imagePath];
    var changed = false;
    for (final path in paths) {
      changed = _applyCaptionText(path, text) || changed;
    }
    return changed;
  }

  bool _applyCaptionText(String imagePath, String text) {
    final tags = parseCaptionText(text, format: _captionFormat);
    final captioned = text.trim().isNotEmpty;
    if (_hasCaption[imagePath] == captioned &&
        listEquals(_tagsByPath[imagePath], tags)) {
      return false;
    }
    _hasCaption[imagePath] = captioned;
    _tagsByPath[imagePath] = tags;
    _tagSetsByPath[imagePath] = tags.toSet();
    return true;
  }

  /// [beforeCommit] prepares the editor against a staged scan. A failed
  /// save discards the staged index, retaining the old type and selection.
  Future<bool> scan({
    required String directoryPath,
    required bool recursive,
    required String captionExtension,
    CaptionFormat captionFormat = CaptionFormat.tags,
    Future<bool> Function(File? selected)? beforeCommit,
  }) async {
    final generation = ++_scanGeneration;
    _isLoading = true;
    _error = null;
    notifyListeners();

    final found = <File>[];
    final captioned = <String, bool>{};
    final tagsByPath = <String, List<String>>{};
    String? error;
    try {
      final images = store.scan(
        directoryPath,
        recursive: recursive,
        captionExtension: captionExtension,
      );
      await for (final (:image, :caption) in images) {
        found.add(image);
        captioned[image.path] = caption.trim().isNotEmpty;
        tagsByPath[image.path] = parseCaptionText(
          caption,
          format: captionFormat,
        );
      }
    } catch (e) {
      error = e.toString();
    }

    // A newer scan superseded this one while it was reading the disk.
    if (generation != _scanGeneration) return false;
    if (beforeCommit != null) {
      final selected = captioned.containsKey(_selectedPath)
          ? selectedFile
          : null;
      final ready = await beforeCommit(selected);
      if (generation != _scanGeneration) return false;
      if (!ready) {
        _isLoading = false;
        _publishPendingWrites(notifyScan: true);
        return false;
      }
    }

    found.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
    _files = found;
    _fileByPath = {for (final f in found) f.path: f};
    _rootPath = directoryPath;
    _dirByPath = {
      for (final f in found) f.path: _relativeDirOf(directoryPath, f.path),
    };
    _subdirectories = _computeSubdirectories();
    // A refresh of the same dataset keeps the chosen scope; a scope whose
    // directory is gone falls back to the whole dataset.
    if (_activeSubdirectory != null &&
        !_subdirectories.any((d) => d.path == _activeSubdirectory)) {
      _activeSubdirectory = null;
    }
    _hasCaption
      ..clear()
      ..addAll(captioned);
    _tagsByPath
      ..clear()
      ..addAll(tagsByPath);
    _tagSetsByPath
      ..clear()
      ..addAll(tagsByPath.map((k, v) => MapEntry(k, v.toSet())));
    _scopedCache = null;
    _tagCountsCache = null;
    _invalidateDerived();
    _captionExtension = captionExtension;
    _imagesByCaption.clear();
    for (final image in found) {
      (_imagesByCaption[captionPathFor(image.path)] ??= []).add(image.path);
    }
    _captionFormat = captionFormat;
    _isLoading = false;
    _error = error;
    if (_selectedPath != null &&
        (!captioned.containsKey(_selectedPath) || !_inScope(_selectedPath!))) {
      _selectedPath = null;
    }
    _publishPendingWrites(notifyScan: true);
    return true;
  }

  /// An image's directory relative to the dataset root, `/`-separated so the
  /// key is stable regardless of the platform separator. `''` is the root.
  static String _relativeDirOf(String root, String imagePath) {
    final rel = p.relative(p.dirname(imagePath), from: root);
    if (rel == '.' || rel.isEmpty) return '';
    return p.split(rel).join('/');
  }

  List<DatasetSubdirectory> _computeSubdirectories() {
    final counts = <String, int>{};
    for (final dir in _dirByPath.values) {
      counts[dir] = (counts[dir] ?? 0) + 1;
    }
    final dirs = counts.keys.toList()
      // The root sorts first; the rest alphabetically, case-insensitively.
      ..sort((a, b) {
        if (a.isEmpty != b.isEmpty) return a.isEmpty ? -1 : 1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });
    return [for (final dir in dirs) DatasetSubdirectory(dir, counts[dir]!)];
  }

  void clear() {
    _scanGeneration++;
    _pendingWrites.clear();
    _files = [];
    _fileByPath = {};
    _imagesByCaption.clear();
    _captionExtension = '.txt';
    _captionFormat = CaptionFormat.tags;
    _hasCaption.clear();
    _tagsByPath.clear();
    _tagSetsByPath.clear();
    _dirByPath = {};
    _rootPath = null;
    _subdirectories = const [];
    _activeSubdirectory = null;
    _scopedCache = null;
    _tagCountsCache = null;
    _invalidateDerived();
    _selectedPath = null;
    _tagFilterExpr = TagFilterGroup.create(TagFilterOp.and);
    _isLoading = false;
    _error = null;
    notifyListeners();
  }
}
