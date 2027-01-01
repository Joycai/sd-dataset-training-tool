import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/tag_filter.dart';
import '../../state/app_state.dart';
import '../../state/dataset_state.dart';
import '../../state/editor_session.dart';
import '../../state/tag_ops.dart';
import '../../theme/app_theme.dart';
import '../../widgets/panel_widgets.dart';
import '../../widgets/tag_gloss.dart';
import '../dialogs/dataset_tag_edit_dialogs.dart';
import '../dialogs/tag_dictionary_dialog.dart';
import 'dataset_filter_panel.dart';
import 'subdirectory_picker.dart';
import 'tag_context_menu.dart';

/// Tags per lazily built chip Wrap. Small enough that one chunk is a few
/// rows (lazy layout stays viewport-bounded), large enough that the scroll
/// extent estimate doesn't wobble.
const int _chunkSize = 60;

/// Right panel, "Dataset" tab: every tag in the dataset with its image count.
/// A checkmark (tinted by the tag's library group, or green if it has none)
/// marks tags present on the current image; click toggles the tag on it;
/// right-click offers gallery filtering and dataset-wide edits.
class DatasetTagsView extends StatefulWidget {
  const DatasetTagsView({super.key, this.active = true});

  /// Whether this tab is the one the IndexedStack shows. Inactive, the view
  /// builds as an empty box: the State survives (filter, sort toggle), but
  /// no notifier subscriptions and no offscreen chip layout.
  final bool active;

  @override
  State<DatasetTagsView> createState() => _DatasetTagsViewState();
}

class _DatasetTagsViewState extends State<DatasetTagsView> {
  String _filter = '';

  /// Owned here, not by the TextField: the field unmounts while the tab is
  /// inactive, and its internal controller would take the typed text with it.
  final TextEditingController _filterController = TextEditingController();

  /// Display order for the tag list — count-descending (the default) or
  /// alphabetical. Purely cosmetic; it also seeds the priority list for
  /// "sort all images' tags…" (see [_confirmReorder]), so the batch
  /// operation applies whichever order is currently on screen.
  bool _sortAlphabetically = false;

  // The alphabetical copy, keyed on the source list's identity — the state
  // hands out a new instance only when captions change, so a plain rebuild
  // (selection move, keystroke) must not re-sort thousands of tags.
  List<DatasetTag>? _sortedCache;
  List<DatasetTag>? _sortedSource;

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  /// [dataset.datasetTags] is already frequency-sorted (and cached); an
  /// alphabetical view is a plain copy, never a mutation of that cache.
  List<DatasetTag> _sortedTags(DatasetState dataset) {
    final tags = dataset.datasetTags;
    if (!_sortAlphabetically) return tags;
    if (!identical(tags, _sortedSource)) {
      _sortedSource = tags;
      _sortedCache = [...tags]..sort((a, b) => a.tag.compareTo(b.tag));
    }
    return _sortedCache!;
  }

  Future<void> _showTagMenu(Offset position, DatasetTag entry) async {
    final dataset = context.read<DatasetState>();
    final appState = context.read<AppState>();
    final action = await showPanelContextMenu<TagMenuAction>(
      context: context,
      position: position,
      items: buildTagMenuItems(
        context,
        tag: entry.tag,
        dictionary: appState.tagDictionary,
        inLibrary: appState.commonTags.contains(entry.tag),
        sections: const TagMenuSections(
          filter: true,
          addToLibrary: true,
          datasetOps: true,
          danger: true,
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (await handleTagMenuAction(context, action, entry.tag)) return;
    switch (action) {
      case TagMenuAction.filterInclude:
        dataset.setTagFilter(entry.tag, exclude: false);
      case TagMenuAction.filterExclude:
        dataset.setTagFilter(entry.tag, exclude: true);
      case TagMenuAction.addToLibrary:
        await appState.addCommonTags([entry.tag]);
      case TagMenuAction.replaceAppend:
        await _showReplaceDialog(entry);
      case TagMenuAction.deleteGlobal:
        await _confirmDelete(entry);
      default:
        break;
    }
  }

  Future<void> _confirmDelete(DatasetTag entry) async {
    final l10n = AppLocalizations.of(context)!;
    final dataset = context.read<DatasetState>();
    final ops = context.read<TagOps>();
    final scope = dataset.activeSubdirectory == null
        ? null
        : subdirectoryLabel(l10n, dataset.activeSubdirectory);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteTagConfirmTitle),
        content: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.deleteTagConfirmContent(entry.count, entry.tag),
                style: const TextStyle(fontSize: 13, height: 1.5),
              ),
              // entry.count already respects the active subdirectory scope
              // (see DatasetState.datasetTags), so this is only naming it —
              // the modal hides the scope banner behind it.
              if (scope != null) ...[
                const SizedBox(height: 8),
                Text(
                  l10n.subdirScopeNotice(scope),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: context.semantic.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.deleteTagConfirmButton(entry.count)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await ops.deleteEverywhere(
      entry.tag,
      label: l10n.opDeleteLabel(entry.tag),
    );
    // Conditions on a tag that no longer exists are stale (an include would
    // blank the gallery); drop them from the expression.
    if (result.changed > 0 &&
        result.failed == 0 &&
        !dataset.datasetTags.any((tag) => tag.tag == entry.tag)) {
      dataset.removeTagFromFilter(entry.tag);
    }
    _showResult(result);
  }

  Future<void> _showReplaceDialog(DatasetTag entry) async {
    final l10n = AppLocalizations.of(context)!;
    final dataset = context.read<DatasetState>();
    final ops = context.read<TagOps>();
    final result = await showDatasetReplaceDialog(
      context,
      entry: entry,
      scopeLabel: dataset.activeSubdirectory == null
          ? null
          : subdirectoryLabel(l10n, dataset.activeSubdirectory),
    );
    if (result == null || !mounted) return;

    final (mode, input) = result;
    final outcome = switch (mode) {
      DatasetEditMode.replace => await ops.replaceEverywhere(
        entry.tag,
        input,
        label: l10n.opReplaceLabel(entry.tag),
      ),
      DatasetEditMode.insertBefore => await ops.insertBeside(
        entry.tag,
        input,
        after: false,
        label: l10n.opInsertLabel(entry.tag),
      ),
      DatasetEditMode.insertAfter => await ops.insertBeside(
        entry.tag,
        input,
        after: true,
        label: l10n.opInsertLabel(entry.tag),
      ),
    };
    _showResult(outcome);
  }

  Future<void> _showAddTagsDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final dataset = context.read<DatasetState>();
    final ops = context.read<TagOps>();
    final result = await showDatasetAddTagsDialog(
      context,
      totalCount: dataset.totalCount,
      filteredCount: dataset.visibleFiles.length,
      scopeLabel: dataset.activeSubdirectory == null
          ? null
          : subdirectoryLabel(l10n, dataset.activeSubdirectory),
    );
    if (result == null || !mounted) return;

    final (input, index, onlyFiltered) = result;
    final outcome = await ops.addEverywhere(
      input,
      index: index,
      files: onlyFiltered ? List.of(dataset.visibleFiles) : null,
      label: l10n.opAddGlobalLabel(input.trim()),
    );
    _showResult(outcome);
  }

  /// Overflow menu on the toolbar: the two dataset-wide sweeps that don't
  /// need a permanent icon of their own. Each item hides itself rather than
  /// showing disabled — an empty dataset has nothing to add to or sort.
  Future<void> _showMoreMenu(BuildContext buttonContext) async {
    final l10n = AppLocalizations.of(context)!;
    final dataset = context.read<DatasetState>();
    final ops = context.read<TagOps>();
    final box = buttonContext.findRenderObject()! as RenderBox;
    final action = await showPanelContextMenu<String>(
      context: context,
      position: box.localToGlobal(Offset(0, box.size.height)),
      items: [
        if (dataset.totalCount > 0 && !ops.busy)
          panelMenuItem(
            context: context,
            value: 'addTags',
            icon: Icons.playlist_add,
            label: l10n.addTagsGlobalTooltip,
          ),
        if (dataset.datasetTags.length > 1 && !ops.busy)
          panelMenuItem(
            context: context,
            value: 'reorder',
            icon: Icons.sort,
            label: l10n.datasetReorderMenuLabel,
          ),
      ],
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'addTags':
        await _showAddTagsDialog();
      case 'reorder':
        await _confirmReorder();
    }
  }

  /// Confirm-and-run for "sort all images' tags…": the priority list is
  /// whatever order this panel is currently showing (see
  /// [_sortAlphabetically]), so the sweep matches what the user is looking
  /// at rather than a hidden order they'd have to guess.
  Future<void> _confirmReorder() async {
    final l10n = AppLocalizations.of(context)!;
    final dataset = context.read<DatasetState>();
    final ops = context.read<TagOps>();
    final priority = _sortedTags(dataset).map((t) => t.tag).toList();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.datasetReorderDialogTitle),
        content: SizedBox(
          width: 380,
          child: Text(
            l10n.datasetReorderDialogContent(dataset.totalCount),
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.applyCountButton(dataset.totalCount)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await ops.reorderEverywhere(
      priority,
      label: l10n.opReorderLabel,
    );
    _showResult(result);
  }

  /// A sweep skips caption files it cannot write, so the snack bar has to
  /// name them — otherwise a failed write is indistinguishable from a file
  /// that simply needed no change.
  void _showResult(BatchRewriteResult result) {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final message = switch ((result.changed, result.failed)) {
      (0, 0) => l10n.noFilesChanged,
      (0, final failed) => l10n.filesFailed(failed),
      (final changed, 0) => l10n.filesUpdated(changed),
      (final changed, final failed) =>
        '${l10n.filesUpdated(changed)} · ${l10n.filesFailed(failed)}',
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    // The inactive tab contributes nothing — and, crucially, watches
    // nothing: returning before the watch() calls drops this element's
    // provider subscriptions, so caption keystrokes and dataset changes no
    // longer rebuild (and the IndexedStack no longer lays out) the full chip
    // wrap of a tab the user cannot see.
    if (!widget.active) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final dataset = context.watch<DatasetState>();
    final session = context.watch<EditorSession>();
    final ops = context.watch<TagOps>();
    // Watched, not read: recoloring a group while this tab is open should
    // repaint its chips immediately.
    final appState = context.watch<AppState>();
    final dictionary = appState.tagDictionary;

    final allTags = _sortedTags(dataset);
    final query = _filter.trim().toLowerCase();
    final visibleTags = query.isEmpty
        ? allTags
        : allTags.where((t) => t.tag.toLowerCase().contains(query)).toList();
    final refs = filterReferencedTags(dataset.tagFilterExpression);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Filter field and actions share one band; the tab above names this
        // view and carries its tag count.
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
          child: Row(
            children: [
              Expanded(
                child: PanelSearchField(
                  hint: l10n.filterTagsHint,
                  controller: _filterController,
                  onChanged: (value) => setState(() => _filter = value),
                  padding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(width: 4),
              PanelIconButton(
                icon: Icons.sort_by_alpha,
                tooltip: l10n.datasetTagSortAlphaTooltip,
                size: 16,
                hitSize: 28,
                color: _sortAlphabetically ? scheme.primary : null,
                onPressed: () =>
                    setState(() => _sortAlphabetically = !_sortAlphabetically),
              ),
              PanelIconButton(
                icon: Icons.translate,
                tooltip: l10n.dictOpenTooltip,
                size: 16,
                hitSize: 28,
                onPressed: () => showTagDictionaryDialog(
                  context,
                  initialQuery: _filter.trim().isEmpty ? null : _filter,
                ),
              ),
              PanelIconButton(
                icon: Icons.filter_alt_off_outlined,
                tooltip: l10n.clearTagFilter,
                size: 16,
                hitSize: 28,
                onPressed: dataset.tagFilterActive
                    ? dataset.clearTagFilter
                    : null,
              ),
              // Add-tags and the batch reorder sweep live in an overflow
              // menu; the Builder provides the button's own context to
              // anchor the popup.
              Builder(
                builder: (buttonContext) => PanelIconButton(
                  icon: Icons.more_horiz,
                  tooltip: l10n.moreActionsTooltip,
                  size: 16,
                  hitSize: 28,
                  onPressed: () => _showMoreMenu(buttonContext),
                ),
              ),
            ],
          ),
        ),
        // Every action in this panel is a sweep, and the scope decides how
        // far it reaches — it has to be visible from here, not only from the
        // navigator on the far side of the window.
        if (dataset.activeSubdirectory != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: _ScopeBanner(
              label: subdirectoryLabel(l10n, dataset.activeSubdirectory),
              onClear: () => dataset.setSubdirectory(null),
            ),
          ),
        if (dataset.tagFilterActive)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: DatasetFilterPanel(dataset: dataset),
          ),
        Expanded(
          child: allTags.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      l10n.datasetTagsEmpty,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: semantic.muted),
                    ),
                  ),
                )
              // Lazy, in chunks: a single Wrap holding one chip per unique
              // tag laid out thousands of text runs on every rebuild. Chunks
              // of [_chunkSize] tags each get their own small Wrap inside a
              // ListView.builder, so build and layout stay bounded by the
              // viewport, not the vocabulary. A chunk boundary can leave one
              // ragged row — invisible in a tag cloud, and the price of
              // wrapping variable-width chips lazily.
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  itemCount:
                      1 + (visibleTags.length + _chunkSize - 1) ~/ _chunkSize,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          l10n.datasetTagsHint,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                            color: semantic.muted,
                          ),
                        ),
                      );
                    }
                    final start = (index - 1) * _chunkSize;
                    final end = start + _chunkSize > visibleTags.length
                        ? visibleTags.length
                        : start + _chunkSize;
                    // The dictionary notifies on its own (a download ticks
                    // every 256 KB) and AppState never forwards that, so the
                    // "not in the dictionary" marking subscribes to it
                    // directly — per chunk, so a tick only rebuilds the
                    // chips actually on screen.
                    return ListenableBuilder(
                      listenable: dictionary,
                      builder: (context, _) => Padding(
                        // Continues the Wrap's runSpacing across the chunk
                        // boundary.
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            for (final entry in visibleTags.sublist(start, end))
                              _DatasetTagChip(
                                entry: entry,
                                applied: session.hasTag(entry.tag),
                                filtered:
                                    refs.included.contains(entry.tag) ||
                                    refs.excluded.contains(entry.tag),
                                // Excluded-only tags show the eye-off glyph; a
                                // tag used both ways keeps the include glyph.
                                filterExclude:
                                    !refs.included.contains(entry.tag) &&
                                    refs.excluded.contains(entry.tag),
                                // Amber outline for a tag danbooru has never
                                // heard of and the user has not added: it can
                                // never be translated or completed, and on a
                                // fresh dataset that is usually a typo.
                                unknown:
                                    dictionary.isReady &&
                                    dictionary.lookup(entry.tag) == null,
                                groupColor: appState
                                    .groupOfTag(entry.tag)
                                    ?.color,
                                enabled: session.hasImage && !ops.busy,
                                onTap: () => session.toggleTag(entry.tag),
                                onContextMenu: (position) =>
                                    _showTagMenu(position, entry),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// Names the subdirectory every operation in this panel is confined to, with
/// a way back out to the whole dataset.
class _ScopeBanner extends StatelessWidget {
  const _ScopeBanner({required this.label, required this.onClear});

  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 5, 5, 5),
      decoration: BoxDecoration(
        color: scheme.primary.withAlpha(23),
        border: Border.all(color: scheme.primary.withAlpha(115)),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        children: [
          Icon(Icons.folder, size: 13, color: scheme.primary),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              l10n.subdirScopeNotice(label),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: scheme.primary),
            ),
          ),
          Tooltip(
            message: l10n.subdirScopeClearTooltip,
            child: InkWell(
              onTap: onClear,
              borderRadius: BorderRadius.circular(99),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(Icons.close, size: 13, color: scheme.primary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DatasetTagChip extends StatelessWidget {
  const _DatasetTagChip({
    required this.entry,
    required this.applied,
    required this.filtered,
    required this.filterExclude,
    required this.unknown,
    required this.enabled,
    required this.onTap,
    required this.onContextMenu,
    this.groupColor,
  });

  final DatasetTag entry;
  final bool applied;
  final bool filtered;
  final bool filterExclude;

  /// Known to neither the dictionary nor the user's own additions.
  final bool unknown;

  final bool enabled;
  final VoidCallback onTap;
  final ValueChanged<Offset> onContextMenu;

  /// Tint from the tag's library group — the same source the caption
  /// editor's chips read — or null if it isn't in any group (or not in the
  /// library at all).
  final int? groupColor;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final group = groupColor == null ? null : Color(groupColor!);

    // The gallery states outrank everything else — they answer what the
    // user is doing right now, not what the tag is. Below that, "applied"
    // takes over the tag's own group color for its fill (an ungrouped tag
    // falls back to the old green), while "unknown" keeps its own amber ring
    // regardless of group, since it is warning about the tag itself. Either
    // way "applied" gets a fixed-color checkmark: with the fill now able to
    // take any group's hue, the check is what still reads the same on every
    // one of them.
    final Color fill;
    final Color border;
    final Color textColor;
    if (filtered) {
      final accent = filterExclude ? scheme.error : scheme.primary;
      fill = Color.alphaBlend(accent.withAlpha(38), semantic.panel);
      border = accent.withAlpha(128);
      textColor = scheme.onSurface;
    } else if (applied) {
      final accent = group ?? semantic.ok;
      fill = Color.alphaBlend(accent.withAlpha(38), semantic.panel);
      border = (unknown ? semantic.warn : accent).withAlpha(128);
      textColor = scheme.onSurface;
    } else {
      // Outline only, fill stays neutral: a grouped-but-unapplied tag is
      // still ordinary inventory, and filling every chip in a group's color
      // would bury "applied" as just another hue among many instead of the
      // one elevated state.
      fill = group == null
          ? semantic.raised
          : Color.alphaBlend(group.withAlpha(20), semantic.raised);
      border = unknown
          ? semantic.warn.withAlpha(105)
          : (group?.withAlpha(140) ?? semantic.line);
      textColor = semantic.muted;
    }

    // Disabled chips dim to 55%. The dim is mixed into the colours rather
    // than applied with an Opacity widget: every chip goes disabled at once
    // (no image selected, or a batch running), and one saveLayer per chip
    // across a few hundred chips cost the raster thread ~10 ms a frame at 4K.
    Color ink(Color color) => enabled
        ? color
        : dimDisabled(color, backdrop: semantic.panel, over: fill);
    final fillColor = enabled
        ? fill
        : dimDisabled(fill, backdrop: semantic.panel);

    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
      decoration: BoxDecoration(
        color: fillColor,
        border: Border.all(color: ink(border)),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (filtered) ...[
            Icon(
              filterExclude ? Icons.block_outlined : Icons.filter_alt_outlined,
              size: 10,
              color: ink(filterExclude ? scheme.error : scheme.primary),
            ),
            const SizedBox(width: 4),
          ] else if (applied) ...[
            Icon(Icons.check, size: 10, color: ink(semantic.ok)),
            const SizedBox(width: 4),
          ],
          Text(
            entry.tag,
            style: TextStyle(fontSize: AppText.small, color: ink(textColor)),
          ),
          TagGlossLabel(entry.tag, color: ink(semantic.muted)),
          const SizedBox(width: 5),
          Text(
            '${entry.count}',
            style: monoStyle(
              context,
              size: AppText.micro,
              color: ink(semantic.muted),
            ),
          ),
        ],
      ),
    );

    final hovering = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: chip,
    );
    // The amber outline says *that* something is off; the tooltip says what.
    // It rides along with the gloss rather than replacing it — a translated
    // tag can still be one the dictionary does not know.
    final gloss = tagGlossTooltip(context, entry.tag);
    final unknownHint = AppLocalizations.of(context)!.dictUnknownTagHint;
    final message = !unknown
        ? gloss
        : gloss == null
        ? unknownHint
        : '$gloss — $unknownHint';

    return GestureDetector(
      onTap: enabled ? onTap : null,
      onSecondaryTapDown: (details) => onContextMenu(details.globalPosition),
      onLongPressStart: (details) => onContextMenu(details.globalPosition),
      child: message == null
          ? hovering
          : Tooltip(message: message, child: hovering),
    );
  }
}
