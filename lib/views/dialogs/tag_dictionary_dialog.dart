import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/tag_dictionary.dart';
import '../../models/tag_translation.dart';
import '../../services/danbooru_api.dart';
import '../../services/danbooru_meta_service.dart';
import '../../services/json_file_dialogs.dart';
import '../../services/tag_dictionary_service.dart';
import '../../services/tag_translation_service.dart';
import '../../state/app_state.dart';
import '../../state/dataset_state.dart';
import '../../state/dictionary_browser.dart';
import '../../state/dictionary_editor.dart';
import '../../state/dictionary_lookup.dart';
import '../../theme/app_theme.dart';
import '../../utils/tag_text.dart';
import '../../widgets/panel_widgets.dart';
import 'tag_dictionary/danbooru_fetch_form.dart';
import 'tag_dictionary/dictionary_batch_form.dart';
import 'tag_dictionary/dictionary_results.dart';
import 'tag_dictionary/dictionary_toolbar.dart';
import 'tag_dictionary/missing_tags_banner.dart';
import 'tag_dictionary/new_tag_form.dart';
import 'tag_dictionary/translation_form.dart';

export '../../state/dictionary_browser.dart'
    show TagDictionaryScope, tagDictionaryScope;

/// The same snapshot, taken off whatever providers [context] can see.
///
/// A nullable read: provider answers null rather than throwing for a `T?`,
/// which is exactly the "opened from somewhere without a workbench above it"
/// case — the settings dialog lives above those providers.
TagDictionaryScope _scopeOf(BuildContext context) =>
    tagDictionaryScope(dataset: context.read<DatasetState?>());

/// The dictionary window: browse and search tags, write their translations,
/// and add vocabulary danbooru does not have.
///
/// Two controls decide what the list holds. "Only this dataset" — on by
/// default, because the vocabulary in front of the user is the vocabulary
/// worth translating — narrows everything to tags the open dataset actually
/// uses, ordered by how many images carry them. Turned off, the list widens
/// to the whole dictionary, which is what a lookup of some tag the dataset has
/// never seen needs. The segments then pick a view of whichever set that is:
/// everything, the untranslated ones, or the user's own additions.
///
/// A non-empty search box matches names *and* translations — searching `长发`
/// is the whole reason a Chinese-speaking user keeps a glossary at all.
///
/// [initialTag] opens straight onto that tag's editor — the path taken from a
/// tag's own context menu, where the user has already picked the tag.
/// [initialQuery] only seeds the search box, for the panel buttons that carry
/// over a filter the user was typing rather than a tag they clicked.
/// [fetchOnOpen] runs the danbooru lookup immediately, for the context-menu
/// entry that promises exactly that.
///
/// [scope] overrides what would be read off [context]. Needed by the workbench
/// shortcut, whose `State.context` sits *above* the providers it installs in
/// its own `build`.
///
/// [api] is injectable for tests; the default talks to danbooru. [batchDelay]
/// overrides the pause between batch-update requests, for tests only.
Future<void> showTagDictionaryDialog(
  BuildContext context, {
  String? initialTag,
  String? initialQuery,
  DanbooruApi? api,
  bool fetchOnOpen = false,
  TagDictionaryScope? scope,
  Duration? batchDelay,
}) {
  final resolved = scope ?? _scopeOf(context);
  return showDialog(
    context: context,
    builder: (_) => ChangeNotifierProvider.value(
      value: context.read<AppState>(),
      child: _TagDictionaryDialog(
        initialTag: initialTag,
        initialQuery: initialQuery,
        api: api,
        fetchOnOpen: fetchOnOpen,
        scope: resolved,
        batchDelay: batchDelay,
      ),
    ),
  );
}

/// What the right column is showing. The forms replace what used to be
/// nested dialogs: a modal on top of a modal hides the very list the user is
/// working against.
enum _DictPane { detail, newTag, fetch, batch }

class _TagDictionaryDialog extends StatefulWidget {
  const _TagDictionaryDialog({
    this.initialTag,
    this.initialQuery,
    this.api,
    this.fetchOnOpen = false,
    this.scope = const TagDictionaryScope(),
    this.batchDelay,
  });

  final String? initialTag;
  final String? initialQuery;
  final DanbooruApi? api;
  final bool fetchOnOpen;
  final TagDictionaryScope scope;

  /// Test override for the pause between batch requests.
  final Duration? batchDelay;

  @override
  State<_TagDictionaryDialog> createState() => _TagDictionaryDialogState();
}

class _TagDictionaryDialogState extends State<_TagDictionaryDialog> {
  late final TextEditingController _searchController = TextEditingController(
    // Seeded so the tag is also *findable* in the list beside its editor —
    // opening onto a selection the list does not contain reads as a glitch.
    text: _initialSelection ?? widget.initialQuery?.trim() ?? '',
  );
  late String _query = _searchController.text;

  /// The tag being edited, in danbooru spelling. Held as a name rather than an
  /// index because the list under it is rebuilt on every keystroke.
  late String? _selected = _initialSelection;

  DictionaryFilter _filter = DictionaryFilter.all;
  _DictPane _pane = _DictPane.detail;

  /// Whether the list is confined to tags the open dataset uses.
  ///
  /// On by default: a hundred thousand danbooru tags are a reference, while
  /// the few hundred in front of the user are the work. Off when there is no
  /// dataset behind this dialog, and off when it was opened onto a tag the
  /// dataset does not have — landing on an editor whose tag the list beside it
  /// cannot show reads as a glitch, and that is exactly the tag-library case.
  late bool _datasetOnly =
      widget.scope.hasDataset &&
      (_initialSelection == null ||
          widget.scope.usageOf(_initialSelection!) != null);

  /// The incoming tag in the spelling the dictionary and glossary key on; a
  /// caption may have handed us `long hair`.
  String? get _initialSelection {
    final tag = widget.initialTag?.trim();
    return tag == null || tag.isEmpty ? null : danbooruTagName(tag);
  }

  late final DictionaryBrowser _browser;
  late final DictionaryEditor _editor;
  late final DictionaryLookup _requests;
  late final Listenable _services;

  /// Whether a lookup is in flight. One at a time by construction — danbooru
  /// asks callers to go easy, and the user is looking at one tag anyway — so
  /// which tag it is for is never in question.
  bool _fetching = false;

  /// Set once the user dismisses the "these tags are not in the dictionary"
  /// banner, for this session only: it is a prompt, and a prompt that cannot
  /// be silenced is an alarm.
  bool _missingDismissed = false;

  @override
  void initState() {
    super.initState();

    _editor = DictionaryEditor(_dictionary, _glossary, widget.scope);
    _browser = DictionaryBrowser(widget.scope, _dictionary, _glossary);
    _requests = DictionaryLookup(
      widget.api ?? DanbooruApi(),
      _meta,
      _dictionary,
      _glossary,
      batchDelay: widget.batchDelay,
    );
    _services = Listenable.merge([_browser, _meta, _requests]);
    if (widget.fetchOnOpen && _selected != null) {
      // After the first frame: the lookup calls setState, and the snack bar it
      // may raise needs a mounted ScaffoldMessenger.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _lookup(_selected!);
      });
    }
  }

  @override
  void dispose() {
    _browser.dispose();
    _requests.dispose();
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Timer? _searchDebounce;

  /// Keystrokes land in the controller immediately; the row recompute waits
  /// out a short pause. Recomputing the list is O(dataset vocabulary) with a
  /// regex fold per tag, and running that between every two keystrokes of a
  /// word is what made typing here stutter. Clearing skips the wait — an
  /// empty query must feel like a reset, not a request.
  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() => _query = value);
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _query = value);
    });
  }

  TagDictionaryService get _dictionary =>
      context.read<AppState>().tagDictionary;

  TagTranslationService get _glossary =>
      context.read<AppState>().tagTranslations;

  DanbooruMetaService get _meta => context.read<AppState>().danbooruMeta;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _select(String tag) => setState(() {
    _selected = tag;
    _pane = _DictPane.detail;
  });

  List<DictionaryRow> _rows() =>
      _browser.rows(datasetOnly: _datasetOnly, filter: _filter, query: _query);
  // --- Mutation ---------------------------------------------------------

  Future<void> _addFromDanbooru(DanbooruTagInfo info) async {
    final l10n = AppLocalizations.of(context)!;
    await _editor.addFromDanbooru(info);
    if (!mounted) return;
    _select(info.name);
    _snack(l10n.dictFetchAdded(info.name));
  }

  Future<void> _addCustomTag(TagDictionaryEntry entry, String gloss) async {
    final l10n = AppLocalizations.of(context)!;
    final added = await _editor.addCustomTag(entry, gloss);
    if (!mounted) return;
    if (!added) {
      _snack(l10n.dictAddTagExists(entry.name));
      return;
    }
    setState(() {
      _searchController.clear();
      _query = '';
      _filter = DictionaryFilter.custom;
      _selected = entry.name;
      _pane = _DictPane.detail;
    });
  }

  /// Takes tags the dataset uses into the dictionary in one write, so a
  /// freshly opened folder stops rendering half its vocabulary as unknown.
  Future<void> _collectMissing(Iterable<String> tags) async {
    final l10n = AppLocalizations.of(context)!;
    final count = await _editor.collectMissing(tags);
    if (count > 0 && mounted) _snack(l10n.dictCollectedCount(count));
  }

  // --- Deleting ----------------------------------------------------------
  //
  // Both of these throw away something the user typed and neither is undoable,
  // so both ask first. They are separate questions: a translation can be wrong
  // for a tag that still belongs in the dictionary, and a hand-added tag can be
  // a mistake while its translation was fine.

  /// Yes/no, with [action] as both the title and the confirming button — the
  /// button that performs a delete should say which delete.
  Future<bool> _confirmDestructive(String action, String message) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(action),
        content: SizedBox(width: 360, child: Text(message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _deleteTranslation(String tag) async {
    final l10n = AppLocalizations.of(context)!;
    if (!await _confirmDestructive(
      l10n.dictDeleteTranslationAction,
      l10n.dictDeleteTranslationConfirm(tag),
    )) {
      return;
    }
    if (mounted) await _glossary.remove([tag]);
  }

  Future<void> _removeCustomTag(String tag) async {
    final l10n = AppLocalizations.of(context)!;
    if (!await _confirmDestructive(
      l10n.dictRemoveCustomAction,
      l10n.dictRemoveCustomConfirm(tag),
    )) {
      return;
    }
    if (mounted) await _editor.removeCustomTag(tag);
  }

  /// A row's own menu: the two deletions, offered only where they apply.
  ///
  /// Right-click reaches them without selecting the row first, which is what
  /// makes clearing out a batch of stray entries bearable.
  Future<void> _showRowMenu(Offset position, DictionaryRow row) async {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final items = [
      if (row.orphan)
        panelMenuItem(
          context: context,
          value: 'collect',
          icon: Icons.library_add_outlined,
          label: l10n.dictCollectAction,
        ),
      if (row.translation != null)
        panelMenuItem(
          context: context,
          value: 'translation',
          icon: Icons.translate,
          label: l10n.dictDeleteTranslationAction,
          color: scheme.error,
        ),
      if (row.custom)
        panelMenuItem(
          context: context,
          value: 'entry',
          icon: Icons.delete_outline,
          label: l10n.dictRemoveCustomAction,
          color: scheme.error,
        ),
    ];
    // A dictionary row the user has neither translated nor added has nothing
    // to delete; an empty menu is worse than none.
    if (items.isEmpty) return;
    final action = await showPanelContextMenu<String>(
      context: context,
      position: position,
      items: items,
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'collect':
        await _collectMissing([row.tag]);
      case 'translation':
        await _deleteTranslation(row.tag);
      case 'entry':
        await _removeCustomTag(row.tag);
    }
  }

  // --- Danbooru lookup ---------------------------------------------------

  /// Fetches [query] — a tag name or a pasted danbooru URL — and selects the
  /// tag it resolves to.
  ///
  /// A tag danbooru has never heard of is not treated as a failure: it comes
  /// back with `knownToDanbooru == false`, and saying so is more useful than an
  /// error, because "danbooru doesn't have this either" is exactly what
  /// confirms a typo.
  Future<DanbooruTagInfo?> _lookup(
    String query, {
    bool select = true,
    bool announceUnknown = true,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _fetching = true);
    try {
      final info = await _requests.fetch(query);
      if (!mounted || info == null) return null;
      setState(() {
        if (select) {
          _selected = info.name;
          // The list is keyed off the search box, so point it at the tag that
          // came back — otherwise the editor shows a tag the list beside it
          // does not contain.
          _searchController.text = info.name;
          _query = info.name;
          _filter = DictionaryFilter.all;
        }
      });
      if (announceUnknown && !info.knownToDanbooru) {
        _snack(l10n.dictFetchUnknown(info.name));
      }
      return info;
    } on DanbooruApiException catch (e) {
      if (mounted) _snack(l10n.dictFetchFailed(e.message));
      return null;
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  /// The single-tag update: fetch, persist the record, and write the answer
  /// into the entry. A tag danbooru does not have gets its "not on danbooru"
  /// mark instead — which is also why this button stays offered on a marked
  /// tag: re-running it is the escape hatch once the tag exists.
  Future<void> _updateFromDanbooru(String tag) async {
    final l10n = AppLocalizations.of(context)!;
    final info = await _lookup(tag, announceUnknown: false);
    if (info == null || !mounted) return;
    if (!info.knownToDanbooru) {
      _snack(l10n.dictDanbooruMarkedMissing(info.name));
      return;
    }
    await _requests.apply(tag, info);
    if (mounted) _snack(l10n.dictDanbooruUpdateDone(info.name));
  }

  /// Tags the batch would fetch: what the list is showing, minus everything
  /// already recorded — found or marked missing alike.
  List<String> _batchCandidates(List<DictionaryRow> rows) => [
    for (final row in rows)
      if (!_meta.has(row.tag)) row.tag,
  ];

  // --- Import / export ---------------------------------------------------

  Future<void> _import() async {
    final l10n = AppLocalizations.of(context)!;
    try {
      final text = await pickAndReadJson();
      if (text == null || !mounted) return;
      final (written, skipped) = await _glossary.importJson(text);
      if (!mounted) return;
      setState(() {});
      _snack(l10n.dictImportSummary(written, skipped));
    } on FormatException catch (e) {
      _snack(l10n.importFailedMsg(e.message));
    } on FileSystemException catch (e) {
      _snack(l10n.importFailedMsg(e.message));
    }
  }

  Future<void> _export() async {
    final l10n = AppLocalizations.of(context)!;
    final glossary = _glossary;
    try {
      final path = await saveJson(
        fileName: 'tag_translations_${glossary.languageCode}.json',
        contents: glossary.exportJson(),
      );
      if (path == null || !mounted) return;
      _snack(l10n.exportedTo(path));
    } on FileSystemException catch (e) {
      if (mounted) _snack(l10n.exportFailedMsg(e.message));
    }
  }

  Future<void> _clearMachineTranslations() async {
    final l10n = AppLocalizations.of(context)!;
    final glossary = _glossary;
    final count = glossary.countBySource(TagTranslationSource.llm);
    if (count == 0) {
      _snack(l10n.dictClearAiNone);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.dictClearAiTitle),
        content: Text(l10n.dictClearAiConfirm(count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final removed = await glossary.clearBySource(TagTranslationSource.llm);
    if (!mounted) return;
    setState(() {});
    _snack(l10n.dictClearAiDone(removed));
  }

  // --- Build -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;

    // The services mutate in place, so the dialog subscribes to them rather
    // than to AppState — which never forwards their notifications.
    return ListenableBuilder(
      listenable: _services,
      builder: (context, _) {
        final rows = _rows();
        final missing = _missingDismissed
            ? const <({String tag, int count})>[]
            : _browser.missingTags();
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 28,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900, maxHeight: 640),
            child: GlassSurface(
              borderRadius: BorderRadius.circular(14),
              blurSigma: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(l10n, semantic),
                  DictionaryToolbar(
                    controller: _searchController,
                    onQueryChanged: _onSearchChanged,
                    selected: _filter,
                    onFilter: (filter) => setState(() => _filter = filter),
                    customCount: _dictionary.customEntries.length,
                    datasetOnly: _datasetOnly,
                    onToggle: widget.scope.hasDataset
                        ? () => setState(() => _datasetOnly = !_datasetOnly)
                        : null,
                    onNewTag: () => setState(() => _pane = _DictPane.newTag),
                    onFetch: () => setState(() => _pane = _DictPane.fetch),
                    fetching: _fetching,
                  ),
                  if (missing.isNotEmpty)
                    MissingTagsBanner(
                      missing: missing,
                      onIgnore: () => setState(() => _missingDismissed = true),
                      onCollectAll: () =>
                          _collectMissing([for (final m in missing) m.tag]),
                      onCollect: (tag) => _collectMissing([tag]),
                    ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, area) => Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            // A fixed 296 leaves a shrunken window's editor
                            // with nothing to lay out in. The list is the
                            // cheaper of the two to narrow, but only down to
                            // where a tag and its gloss still read.
                            width: (area.maxWidth * 0.36).clamp(200.0, 296.0),
                            child: DictionaryResults(
                              rows: rows,
                              selected: _selected,
                              datasetOnly: _datasetOnly,
                              filter: _filter,
                              query: _query,
                              onSelect: _select,
                              onCollect: (tag) => _collectMissing([tag]),
                              onMenu: _showRowMenu,
                            ),
                          ),
                          Container(width: 1, color: semantic.line),
                          Expanded(child: _rightPane(l10n, semantic)),
                        ],
                      ),
                    ),
                  ),
                  _footer(l10n, semantic),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header(
    AppLocalizations l10n,
    AppSemanticColors semantic,
  ) => Container(
    padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: semantic.line)),
    ),
    child: Row(
      children: [
        Icon(
          Icons.translate,
          size: 15,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 8),
        Text(
          l10n.dictManagerTitle,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(width: 10),
        // Which glossary is being edited is the one thing a user must not have
        // to guess: translations are per language, and the language follows
        // the app's own setting.
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.dictManagerCounts(
                  _glossary.languageCode.toUpperCase(),
                  _dictionary.entryCount,
                  _dictionary.customEntries.length,
                  _glossary.count,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppText.micro,
                  color: semantic.muted,
                ),
              ),
              // An unreadable glossary file otherwise looks exactly like an
              // empty one, which invites the user to translate everything a
              // second time — and, when the file came from a newer build, this
              // is also the only sign that their edits are being refused.
              if (_glossary.lastError case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_outlined,
                        size: 12,
                        color: semantic.warn,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          l10n.dictGlossaryError(error),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppText.micro,
                            color: semantic.warn,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        PanelIconButton(
          icon: Icons.close,
          tooltip: l10n.close,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );

  Widget _rightPane(AppLocalizations l10n, AppSemanticColors semantic) {
    switch (_pane) {
      case _DictPane.newTag:
        return NewTagForm(
          onCancel: () => setState(() => _pane = _DictPane.detail),
          onSubmit: _addCustomTag,
        );
      case _DictPane.fetch:
        return DanbooruFetchForm(
          initial: _selected ?? _query.trim(),
          fetching: _fetching,
          onCancel: () => setState(() => _pane = _DictPane.detail),
          onLookup: (query) => _lookup(query, select: false),
          isKnownLocally: (name) => _dictionary.lookup(name) != null,
          onWrite: _addFromDanbooru,
          onOpen: _select,
        );
      case _DictPane.batch:
        final rows = _rows();
        final candidates = _batchCandidates(rows);
        return DictionaryBatchForm(
          pending: candidates,
          cached: rows.length - candidates.length,
          marked: [
            for (final row in rows)
              if (_meta.isMissing(row.tag)) row.tag,
          ].length,
          running: _requests.running,
          finished: _requests.finished,
          done: _requests.done,
          total: _requests.total,
          current: _requests.current,
          updated: _requests.updated,
          markedMissing: _requests.markedMissing,
          failed: _requests.failed,
          error: _requests.error,
          onStart: () => _requests.runBatch(candidates),
          onStop: _requests.cancel,
          onClose: () => setState(() {
            _pane = _DictPane.detail;
            _requests.dismissSummary();
          }),
        );
      case _DictPane.detail:
        final selected = _selected;
        if (selected == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                l10n.dictSelectHint,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppText.secondary,
                  color: semantic.muted,
                ),
              ),
            ),
          );
        }
        return TranslationForm(
          // Refresh the fields in place when a lookup fills an empty note.
          key: ValueKey((_glossary.languageCode, selected)),
          tag: selected,
          entry: _glossary.lookup(selected),
          dictionaryEntry: _dictionary.lookup(selected),
          custom: _browser.isCustom(selected),
          // The session cache first — it is fresher within one dialog — then
          // whatever an earlier session recorded.
          info: _requests.infoFor(selected),
          fetching: _fetching,
          datasetUsage: widget.scope.usageOf(selected),
          datasetImages: widget.scope.imageCount,
          glossaryLanguage: _glossary.languageCode,
          onSave: (text, note, source) =>
              _editor.saveTranslation(selected, text, note, source),
          onFetch: () => _updateFromDanbooru(selected),
          onDeleteTranslation: () => _deleteTranslation(selected),
          onRemoveCustom: () => _removeCustomTag(selected),
          // Only offered when danbooru has the tag and this dictionary does
          // not — otherwise there is nothing to add.
          onAddFromDanbooru: _dictionary.lookup(selected) == null
              ? _addFromDanbooru
              : null,
        );
    }
  }

  Widget _footer(AppLocalizations l10n, AppSemanticColors semantic) =>
      Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 12, 6),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: semantic.line)),
        ),
        // The hint is the *only* flex child, so it absorbs every pixel of
        // slack and the actions keep the right edge. `Expanded` + `Flexible`
        // does not: those are two flex children of equal weight, so the
        // actions get half the band and align right within that half — which
        // is the middle of the footer.
        child: LayoutBuilder(
          builder: (context, band) => Row(
            children: [
              Expanded(
                child: Text(
                  l10n.dictFooterHint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppText.micro,
                    color: semantic.muted,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Bounded from the outside — a non-flex Row child is handed
              // unbounded width, and an unbounded Wrap never wraps — so three
              // long localized labels break onto a second line instead of off
              // the edge.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: band.maxWidth * 0.78),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: () => setState(() => _pane = _DictPane.batch),
                      icon: const Icon(Icons.cloud_sync_outlined, size: 14),
                      label: Text(
                        l10n.dictBatchAction,
                        style: const TextStyle(fontSize: AppText.secondary),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _clearMachineTranslations,
                      icon: const Icon(Icons.auto_awesome_outlined, size: 14),
                      label: Text(
                        l10n.dictClearAiAction,
                        style: const TextStyle(fontSize: AppText.secondary),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _import,
                      icon: const Icon(Icons.file_download_outlined, size: 14),
                      label: Text(
                        l10n.dictImportAction,
                        style: const TextStyle(fontSize: AppText.secondary),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _glossary.isEmpty ? null : _export,
                      icon: const Icon(Icons.file_upload_outlined, size: 14),
                      label: Text(
                        l10n.dictExportAction,
                        style: const TextStyle(fontSize: AppText.secondary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
