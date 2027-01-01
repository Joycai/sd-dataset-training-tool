import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';

import '../models/caption_type.dart';
import '../services/dataset_store.dart';
import '../utils/tag_text.dart';

enum SaveState { clean, dirty, saving, saved, error }

/// Owns the caption being edited for the currently selected image: the text
/// controller, the parsed tag list, and a debounced autosave.
///
/// The center editor and the tag library both mutate the caption through this
/// object so they stay in sync.
class EditorSession extends ChangeNotifier {
  EditorSession({DatasetStore store = const DatasetStore()}) : _store = store {
    captionController.addListener(_onTextChanged);
  }

  final DatasetStore _store;

  static const autoSaveDelay = Duration(milliseconds: 800);

  final TextEditingController captionController = TextEditingController();

  File? _image;
  String _captionPath = '';
  List<String> _tagList = [];
  // Lazy Set mirror of [_tagList]: [hasTag] is called once per chip by the
  // tag library and the dataset tags panel, so membership must not be a list
  // scan. Every mutation reassigns [_tags] (never edits in place), so the
  // setter below is the single invalidation point.
  Set<String>? _tagSet;

  List<String> get _tags => _tagList;
  set _tags(List<String> value) {
    _tagList = value;
    _tagSet = null;
  }

  String? _anchorTag;
  SaveState _saveState = SaveState.clean;
  // Read errors also use SaveState.error, but have no edits to protect.
  bool _writeFailed = false;
  bool _missingCaption = false;
  DateTime? _lastSavedAt;
  String? _lastError;
  int? _imageWidth;
  int? _imageHeight;
  int? _imageBytes;
  Timer? _autoSaveTimer;
  bool _autoSaveEnabled = true;
  CaptionFormat _format = CaptionFormat.tags;
  bool _suppressTextEvents = false;
  String _lastText = '';
  int _loadGeneration = 0;
  int _editVersion = 0;

  /// Notified after every successful save with the caption's on-disk text,
  /// so the dataset can update status dots and its tag index without
  /// rescanning.
  void Function(String imagePath, String captionText)? onSaved;

  File? get image => _image;
  String get captionPath => _captionPath;
  List<String> get tags => _tags;
  SaveState get saveState => _saveState;
  bool get hasFailedWrite => _writeFailed;
  bool get hasFailedRead => _saveState == SaveState.error && !_writeFailed;
  DateTime? get lastSavedAt => _lastSavedAt;
  String? get lastError => _lastError;
  int? get imageWidth => _imageWidth;
  int? get imageHeight => _imageHeight;
  int? get imageBytes => _imageBytes;
  bool get hasImage => _image != null;

  /// Snapshot for asynchronous edits. A reload invalidates outstanding work
  /// even when the user leaves and returns to exactly the same caption.
  ({int generation, String? imagePath, String captionPath}) get captionTarget =>
      (
        generation: _loadGeneration,
        imagePath: _image?.path,
        captionPath: _captionPath,
      );

  /// The caption format of the loaded image's active type. The caption panel
  /// keys its tabs on this; the tag mutators below no-op for JSON, whose
  /// documents cannot be rebuilt from a flat tag list.
  CaptionFormat get format => _format;

  /// The parts a tag view should render as tags. For Anima Tag that is
  /// [tags] without the natural-language tail — the tail is a sentence with
  /// its own editor, and showing it as a chip is what made it read (and
  /// behave) like a tag. Always a prefix of [tags], so a chip's index is
  /// still an index into [tags] for [reorderTag] and [replaceTagAt].
  List<String> get captionTags =>
      _format == CaptionFormat.animaTag ? splitAnimaParts(_tags).tags : _tags;

  /// The Anima Tag caption's natural-language description, empty when it has
  /// none. Always empty for the other formats, which have no such part.
  String get description => _format == CaptionFormat.animaTag
      ? (splitAnimaParts(_tags).nl ?? '')
      : '';

  /// Replaces the Anima Tag description; a blank value removes it (and with
  /// it the period that introduced it). The tags are untouched.
  void setDescription(String text) {
    if (!tagsEditable || _format != CaptionFormat.animaTag) return;
    final trimmed = text.trim();
    if (trimmed == description) return;
    _tags = [
      ...splitAnimaParts(_tags).tags,
      if (trimmed.isNotEmpty) '$animaNlPrefix$trimmed',
    ];
    _writeTagsToText();
  }

  // ignore: avoid_setters_without_getters
  set autoSaveEnabled(bool value) {
    _autoSaveEnabled = value;
    if (!value) _autoSaveTimer?.cancel();
  }

  /// [format] is the active caption type's format: prose parses the caption
  /// into sentence segments (split on `,`/`.` and their full-width forms,
  /// punctuation kept, joined back with spaces), JSON parses the string
  /// leaves for display and disables tag-level editing.
  Future<bool> load(
    File imageFile,
    String captionExtension, {
    CaptionFormat format = CaptionFormat.tags,
    bool Function()? isCurrent,
  }) async {
    // Invalidate old requests immediately, even while a save is in flight.
    final generation = ++_loadGeneration;
    bool stale() => generation != _loadGeneration || isCurrent?.call() == false;
    if (!await flush() || stale()) return false;
    final version = _editVersion;
    final captionPath = captionPathOf(imageFile.path, captionExtension);

    String content = '';
    var missing = false;
    String? error;
    int? bytes;
    try {
      final loaded = await _store.readCaption(captionPath);
      missing = loaded == null;
      content = loaded ?? '';
      bytes = await _store.imageLength(imageFile.path);
    } catch (e) {
      error = e.toString();
    }

    if (stale()) return false;

    // The old caption remains editable while the new file is being read.
    if (_editVersion != version) {
      if (!await flush() || stale()) return false;
      if (_captionPath == captionPath) {
        content = captionController.text;
        missing = _missingCaption;
      }
    }
    _format = format;
    _editVersion++;
    _missingCaption = missing;
    _image = imageFile;
    _captionPath = captionPath;
    _imageBytes = bytes;
    _imageWidth = null;
    _imageHeight = null;
    _lastError = error;
    _saveState = error == null ? SaveState.clean : SaveState.error;
    _setText(content);
    _tags = _parseTags(content);
    // _anchorTag is deliberately kept: it re-activates on images that
    // contain the tag and lies dormant on those that don't.
    notifyListeners();
    return true;
  }

  Future<bool> unload({
    bool Function()? isCurrent,
    bool resetFormat = false,
  }) async {
    final generation = ++_loadGeneration;
    if (!await flush() ||
        generation != _loadGeneration ||
        isCurrent?.call() == false) {
      return false;
    }
    _editVersion++;
    _image = null;
    _missingCaption = false;
    if (resetFormat) _format = CaptionFormat.tags;
    _captionPath = '';
    _imageWidth = null;
    _imageHeight = null;
    _imageBytes = null;
    _tags = [];
    _anchorTag = null;
    _saveState = SaveState.clean;
    _lastError = null;
    _setText('');
    notifyListeners();
    return true;
  }

  /// Reported by the preview once the image is decoded; the status bar shows
  /// the resolution from here.
  void setImageDimensions(int width, int height) {
    if (_imageWidth == width && _imageHeight == height) return;
    _imageWidth = width;
    _imageHeight = height;
    notifyListeners();
  }

  // --- Tag operations -------------------------------------------------

  bool hasTag(String tag) => (_tagSet ??= _tagList.toSet()).contains(tag);

  /// The insertion anchor: newly added tags are inserted right after this
  /// tag, and the anchor then moves onto the tag just inserted — exactly like
  /// a text caret. Null (or the anchor tag being absent from the current
  /// image) means the default append-at-end.
  ///
  /// The anchor is remembered by *name* across image switches: images that
  /// contain the tag re-activate it, images that don't silently fall back to
  /// appending (the memory is kept for the next image that has it).
  ///
  /// Every add path — AI suggestions, tag library, the add input — funnels
  /// through [_insertTags], so one anchor covers them all.
  String? get anchorTag =>
      (_anchorTag != null && hasTag(_anchorTag!)) ? _anchorTag : null;

  void setAnchorTag(String? tag) {
    if (tag == _anchorTag) return;
    _anchorTag = tag;
    notifyListeners();
  }

  void clearAnchor() => setAnchorTag(null);

  /// Moves the anchor to the previous/next tag ([delta] of -1/1), cycling
  /// through every after-a-tag slot plus the append-at-end state (null).
  void moveAnchor(int delta) {
    if (_tags.isEmpty) return;
    final current = anchorTag;
    if (current == null) {
      setAnchorTag(delta > 0 ? _tags.first : _tags.last);
      return;
    }
    final next = _tags.indexOf(current) + delta;
    setAnchorTag((next < 0 || next >= _tags.length) ? null : _tags[next]);
  }

  void applyTag(String tag) {
    if (hasTag(tag)) return;
    _insertTags([tag]);
  }

  /// Adds all non-duplicate [tags] in a single pass and notifies listeners once.
  void applyTags(Iterable<String> tags) {
    if (!tagsEditable) return;
    final seen = <String>{...(_tagSet ??= _tagList.toSet())};
    final added = <String>[];
    for (final tag in tags) {
      if (seen.add(tag)) added.add(tag);
    }
    if (added.isNotEmpty) _insertTags(added);
  }

  /// Whether tag-level edits apply to this caption. JSON captions are
  /// edited as text (or via the assistant); a flat tag list cannot be
  /// serialized back into their document, so every mutator below bails.
  bool get tagsEditable => !hasFailedRead && _format != CaptionFormat.json;

  /// Whether two identical parts mean the same thing twice. They do for
  /// tags — an image either carries `1girl` or it does not — so the tag
  /// paths fold duplicates away. A paragraph may legitimately repeat a
  /// sentence, and [parseSentenceText] keeps both, so prose must not.
  bool get _duplicatesCollapse => _format != CaptionFormat.prose;

  /// Removes every part equal to [tag].
  ///
  /// By value, because that is what a tag is: the caller has a tag name, not
  /// a row. For prose — where the same sentence can appear twice and the
  /// caller means one of them — use [removeSentenceAt].
  void removeTag(String tag) {
    if (!tagsEditable) return;
    if (!hasTag(tag)) return;
    // The anchor memory intentionally survives: this image just falls back
    // to appending, and the next image containing the tag re-activates it.
    _tags = _tags.where((t) => t != tag).toList();
    _writeTagsToText();
  }

  /// Removes the part at [index] and nothing else — the delete a *row* owns.
  ///
  /// The sentence view deletes through this rather than [removeTag]: a
  /// paragraph that says the same thing twice would otherwise lose both rows
  /// to one click, since [removeTag] matches by value.
  void removeSentenceAt(int index) {
    if (!tagsEditable || index < 0 || index >= _tags.length) return;
    final removed = _tags[index];
    _tags = [..._tags]..removeAt(index);
    // The anchor is a name; it only stops resolving if no copy is left.
    if (removed == _anchorTag && !hasTag(removed)) _anchorTag = null;
    _writeTagsToText();
  }

  void toggleTag(String tag) => hasTag(tag) ? removeTag(tag) : applyTag(tag);

  void addTagsFromInput(String input) {
    _insertTags(_parseFragment(input).where((t) => !hasTag(t)).toList());
  }

  void _insertTags(List<String> parts) {
    if (!tagsEditable || parts.isEmpty) return;
    final anchor = anchorTag;
    // "At the end" means after the last tag, not after an Anima Tag caption's
    // natural-language tail — that one is always the last part there.
    final end = _format == CaptionFormat.animaTag
        ? _tags.indexWhere(isAnimaNlPart)
        : -1;
    final at = anchor == null
        ? (end < 0 ? _tags.length : end)
        : _tags.indexOf(anchor) + 1;
    _tags = [..._tags]..insertAll(at, parts);
    if (anchor != null) {
      // The anchor rides along onto the newest insert, so consecutive adds
      // land in click order and the highlight always marks the true slot.
      _anchorTag = parts.last;
    }
    _writeTagsToText();
  }

  void reorderTag(int oldIndex, int newIndex) {
    if (!tagsEditable || oldIndex == newIndex) return;
    final next = [..._tags];
    final tag = next.removeAt(oldIndex);
    next.insert(newIndex, tag);
    _tags = next;
    // The anchor is a tag name; it follows the tag wherever it moves.
    _writeTagsToText();
  }

  /// Replaces the tag at [index] with the (comma-splittable) replacement.
  void replaceTagAt(int index, String replacement) {
    if (!tagsEditable) return;
    final replaced = _tags[index];
    // Editing an Anima Tag caption's natural-language tail edits a sentence,
    // not a tag list: without the marker the rewritten sentence would come
    // back split on its own commas.
    // …and editing an ordinary tag stays tag editing: the replacement is a
    // fragment, so a period in it must not start a description.
    final parts = _format == CaptionFormat.animaTag && isAnimaNlPart(replaced)
        ? _parseTags(
            isAnimaNlPart(replacement)
                ? replacement
                : '$animaNlPrefix${replacement.trim()}',
          )
        : _parseFragment(replacement);
    final next = [..._tags];
    next.removeAt(index);
    // Re-de-duplicate against the remaining tags — but only where duplicates
    // are meaningless. Two identical tags on one image are one tag; two
    // identical sentences in a paragraph are two sentences, and folding the
    // edited one away would silently drop the row the user just typed into.
    final List<String> inserted;
    if (_duplicatesCollapse) {
      final seen = next.toSet();
      inserted = parts.where(seen.add).toList();
    } else {
      inserted = parts;
    }
    next.insertAll(index, inserted);
    _tags = next;
    // Renaming the anchored tag keeps the anchor on its successor.
    if (replaced == _anchorTag && inserted.isNotEmpty) {
      _anchorTag = inserted.last;
    }
    _writeTagsToText();
  }

  // --- Saving ---------------------------------------------------------

  // A background write becomes visible before the rest of the batch
  // finishes. Never replace a live draft or an edit awaiting retry.
  void acceptCaptionWrite(String path, String text) {
    if (path != _captionPath ||
        (_saveState != SaveState.clean && _saveState != SaveState.saved)) {
      return;
    }
    _missingCaption = false;
    if (_lastText == text) return;
    _editVersion++;
    _setText(text);
    _tags = _parseTags(text);
    _saveState = SaveState.clean;
    notifyListeners();
  }

  Future<void>? _pendingSave;

  Future<void> save() async {
    while (_pendingSave != null) {
      await _pendingSave;
      if (_saveState != SaveState.dirty ||
          _image == null ||
          _captionPath.isEmpty) {
        return;
      }
    }
    // A failed read leaves a placeholder, not a new blank document.
    // A failed write, by contrast, still has recoverable edits to retry.
    if (hasFailedRead) return;
    final clean =
        _saveState == SaveState.clean || _saveState == SaveState.saved;
    if (clean && !_missingCaption) return;
    final pending = _save(createOnly: clean);
    _pendingSave = pending;
    try {
      await pending;
    } finally {
      if (identical(_pendingSave, pending)) _pendingSave = null;
    }
    if (_saveState == SaveState.dirty &&
        _image != null &&
        _captionPath.isNotEmpty) {
      await save();
    }
  }

  Future<void> _save({required bool createOnly}) async {
    if (_image == null || _captionPath.isEmpty) return;
    _autoSaveTimer?.cancel();
    final path = _captionPath;
    final text = captionController.text;
    final version = _editVersion;
    _saveState = SaveState.saving;
    notifyListeners();
    try {
      final existing = await _store.withCaptionWriter(path, () async {
        if (createOnly) {
          final current = await _store.readCaption(path);
          if (current != null) return current;
        }
        await _store.writeCaption(path, text);
        return null;
      });
      if (path != _captionPath) return; // switched image mid-write
      if (_editVersion != version) {
        // Newer edits arrived while this write was in flight; keep dirty so
        // flush()/save() persists them instead of dropping them.
        _saveState = SaveState.dirty;
        notifyListeners();
        return;
      }
      _writeFailed = false;
      _missingCaption = false;
      if (existing != null) {
        _saveState = SaveState.clean;
        acceptCaptionWrite(path, existing);
        notifyListeners();
        return;
      }
      _saveState = SaveState.saved;
      _lastSavedAt = DateTime.now();
      _lastError = null;
      onSaved?.call(_image!.path, text);
    } catch (e) {
      if (path != _captionPath) return;
      _writeFailed = true;
      _saveState = SaveState.error;
      _lastError = e.toString();
    }
    notifyListeners();
  }

  /// Returns false if the current edits could not be saved. A later attempt
  /// retries a failed write, but never writes an unreadable, unedited file.
  Future<bool> flush() async {
    while (_pendingSave != null ||
        _saveState == SaveState.dirty ||
        _writeFailed) {
      if (_pendingSave != null) {
        await _pendingSave;
      } else {
        if (_image == null) return false;
        await save();
      }
      if (_saveState == SaveState.error) return false;
    }
    return true;
  }

  // --- Internals ------------------------------------------------------

  void _onTextChanged() {
    if (_suppressTextEvents) return;
    // The controller also notifies on cursor/selection changes; only actual
    // text edits should mark the session dirty and fan out rebuilds.
    final text = captionController.text;
    if (text == _lastText) return;
    if (hasFailedRead) {
      _setText(_lastText);
      return;
    }
    _lastText = text;
    _editVersion++;
    _tags = _parseTags(text);
    // A raw text edit needs no anchor bookkeeping: the anchor is a name and
    // simply deactivates while absent from the parsed list.
    _saveState = SaveState.dirty;
    _autoSaveTimer?.cancel();
    if (_autoSaveEnabled && _image != null) {
      _autoSaveTimer = Timer(autoSaveDelay, save);
    }
    notifyListeners();
  }

  void _writeTagsToText() {
    final text = joinCaptionText(_tags, format: _format);
    // The Anima Tag join moves the natural-language tail back to last place
    // whatever the part list said, so re-derive the list from the text the
    // file will hold — otherwise a tail dragged mid-list keeps rendering
    // there while the caption on disk reads differently.
    if (_format == CaptionFormat.animaTag) _tags = _parseTags(text);
    _editVersion++;
    _setText(text);
    _saveState = SaveState.dirty;
    _autoSaveTimer?.cancel();
    if (_autoSaveEnabled && _image != null) {
      _autoSaveTimer = Timer(autoSaveDelay, save);
    }
    notifyListeners();
  }

  void _setText(String text) {
    _suppressTextEvents = true;
    captionController.text = text;
    _suppressTextEvents = false;
    _lastText = text;
  }

  /// For whole caption text — file contents, the editor's own text box.
  List<String> _parseTags(String text) =>
      parseCaptionText(text, format: _format);

  /// For text the user typed into an add/rename box. Not the same grammar:
  /// see [parseCaptionFragment].
  List<String> _parseFragment(String text) =>
      parseCaptionFragment(text, format: _format);

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    captionController.removeListener(_onTextChanged);
    captionController.dispose();
    super.dispose();
  }
}
