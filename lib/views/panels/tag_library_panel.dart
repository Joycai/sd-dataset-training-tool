import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/tag_group.dart';
import '../../state/app_state.dart';
import '../../state/dataset_state.dart';
import '../../state/editor_session.dart';
import '../../state/library_filter.dart';
import '../../state/library_selection.dart';
import '../../state/tag_ops.dart';
import '../../state/workbench_layout.dart';
import '../../theme/app_theme.dart';
import '../../widgets/panel_widgets.dart';
import '../../widgets/tag_gloss.dart';
import '../dialogs/library_dialogs.dart';
import '../dialogs/tag_ai_group_dialog.dart';
import '../dialogs/tag_dictionary_dialog.dart';
import '../dialogs/tag_group_dialog.dart';
import '../dialogs/tag_merge_dialog.dart';
import 'dataset_tags_view.dart';
import 'library_controls.dart';
import 'library_group_section.dart';
import 'new_library_tags.dart';
import 'tag_context_menu.dart';

/// Right panel: two tabs sharing the column — the reusable tag library and
/// the dataset-wide tag list.
class TagLibraryPanel extends StatefulWidget {
  const TagLibraryPanel({super.key, this.filterFocusNode});

  /// Focused by the workbench-level Ctrl+F shortcut.
  final FocusNode? filterFocusNode;

  @override
  State<TagLibraryPanel> createState() => _TagLibraryPanelState();
}

class _TagLibraryPanelState extends State<TagLibraryPanel> {
  @override
  void initState() {
    super.initState();
    // Ctrl+F targets the library's filter field; if the dataset tab is
    // showing, typing would land in an invisible field — switch first.
    widget.filterFocusNode?.addListener(_onFilterFocus);
  }

  @override
  void dispose() {
    widget.filterFocusNode?.removeListener(_onFilterFocus);
    super.dispose();
  }

  void _onFilterFocus() {
    if (widget.filterFocusNode?.hasFocus == true) {
      context.read<WorkbenchLayout>().showInspectorTab(InspectorTab.library);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    // The tab lives in the shared layout state: the icon rail selects it
    // too, so it cannot be owned by this panel.
    final layout = context.watch<WorkbenchLayout>();
    final tab = layout.inspectorTab;
    // Counts ride on the tab labels, which is why the views below no longer
    // need a title row of their own. select (not watch): the tab strip must
    // not rebuild on every unrelated library edit.
    final libraryCount = context.select<AppState, int>(
      (s) => s.commonTags.length,
    );
    final datasetCount = context.select<DatasetState, int>(
      (s) => s.datasetTags.length,
    );

    // The divider to the center column is drawn by the resize handle.
    return Container(
      color: semantic.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
            child: Row(
              children: [
                // Loose-fit Flexible on both tabs (no Spacer in this row):
                // long localized labels ellipsize instead of overflowing the
                // panel's minimum width.
                Flexible(
                  child: PanelTab(
                    label: '${l10n.rightTabLibrary}  $libraryCount',
                    selected: tab == InspectorTab.library,
                    onTap: () => layout.showInspectorTab(InspectorTab.library),
                  ),
                ),
                Flexible(
                  child: PanelTab(
                    label: '${l10n.rightTabDataset}  $datasetCount',
                    selected: tab == InspectorTab.dataset,
                    onTap: () => layout.showInspectorTab(InspectorTab.dataset),
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            // IndexedStack keeps both tabs' State objects alive so filter
            // text, status pills and organize-mode selections survive
            // switching — but the hidden side builds as a SizedBox.shrink
            // (see the `active` flags): a mounted-but-inactive tab used to
            // keep watching four notifiers and re-laying-out its whole chip
            // wrap on every caption keystroke, offscreen.
            child: IndexedStack(
              index: tab.index,
              sizing: StackFit.expand,
              children: [
                _LibraryView(
                  filterFocusNode: widget.filterFocusNode,
                  active: tab == InspectorTab.library,
                ),
                DatasetTagsView(active: tab == InspectorTab.dataset),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The reusable tag library. Click applies a tag to the current image, click
/// again removes it; tags found in the image but missing from the library
/// surface in the "new tags" group.
///
/// Everything above the tag rows exists for one reason: a library that has
/// grown past a screenful. Groups fold (and stay folded across restarts), each
/// group shows two rows at a time, the status filter narrows to what the
/// current image does or does not carry, and the dataset switch hides library
/// tags this dataset never uses.
class _LibraryView extends StatefulWidget {
  const _LibraryView({this.filterFocusNode, this.active = true});

  final FocusNode? filterFocusNode;

  /// Whether this tab is the one the IndexedStack shows. Inactive, the view
  /// builds as an empty box: the State survives (filter, pills, selections),
  /// but no notifier subscriptions and no offscreen chip layout.
  final bool active;

  @override
  State<_LibraryView> createState() => _LibraryViewState();
}

class _LibraryViewState extends State<_LibraryView> {
  String _filter = '';

  /// Owned here, not by the TextField: the field unmounts while the tab is
  /// inactive, and its internal controller would take the typed text with it.
  final TextEditingController _filterController = TextEditingController();
  LibraryStatus _status = LibraryStatus.all;

  /// Hides library tags no image in the current scope carries — the other
  /// axis of "too many tags": a library shared across datasets holds tags
  /// that are simply not this dataset's business.
  bool _datasetOnly = false;

  /// Organize mode: clicks select instead of applying, and the bottom bar
  /// moves / merges / deletes the selection. Pure library editing — the
  /// current image is not touched.
  bool _organizeMode = false;

  final _selection = LibrarySelection();
  Set<String> get _selected => _selection.selected;
  late final _dialogs = LibraryDialogs(
    context,
    onCleared: () => setState(_selection.clear),
  );

  @override
  void dispose() {
    _filterController.dispose();
    super.dispose();
  }

  /// Sections the user opened past the two-row cap. Per session, unlike the
  /// collapsed state: "show me the rest of this group" is a momentary need,
  /// while a folded group is a filing decision.
  final Set<String> _expanded = {};

  /// Bumped on every arrow reorder so [AnimatedReorderColumn] slides the
  /// sections; other layout shifts stay instant.
  int _reorderTick = 0;

  Future<void> _showTagMenu(
    BuildContext context,
    Offset position,
    String tag,
  ) async {
    final appState = context.read<AppState>();
    final dataset = context.read<DatasetState>();
    final action = await showPanelContextMenu<TagMenuAction>(
      context: context,
      position: position,
      items: buildTagMenuItems(
        context,
        tag: tag,
        dictionary: appState.tagDictionary,
        sections: const TagMenuSections(filter: true, removeFromLibrary: true),
      ),
    );
    if (!context.mounted) return;
    if (await handleTagMenuAction(context, action, tag)) return;
    switch (action) {
      case TagMenuAction.filterInclude:
        dataset.setTagFilter(tag, exclude: false);
      case TagMenuAction.filterExclude:
        dataset.setTagFilter(tag, exclude: true);
      case TagMenuAction.removeFromLibrary:
        await appState.removeCommonTags([tag]);
      default:
        break;
    }
  }

  /// Organize-mode context menu: the same three-section shape as the normal
  /// tag menu (info is meaningless here, so it starts at "selection") — a
  /// selection section for the clicked tag, the send-to-group actions, and a
  /// danger section last. [clickedTag] drives the selection toggle and "select
  /// all in group"; [targets] is the whole selection when the clicked tag is
  /// part of it, otherwise just the clicked tag, and is what the send/remove
  /// actions act on.
  Future<void> _showSendMenu(
    Offset position,
    String clickedTag,
    List<String> targets,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final clickedSelected = _selected.contains(clickedTag);
    final siblings =
        appState.groupOfTag(clickedTag)?.tags ?? appState.ungroupedTags;

    final action = await showPanelContextMenu<String>(
      context: context,
      position: position,
      items: [
        panelMenuItem(
          context: context,
          value: clickedSelected ? 'deselect' : 'select',
          icon: clickedSelected
              ? Icons.check_box_outlined
              : Icons.check_box_outline_blank,
          label: clickedSelected
              ? l10n.groupEditDeselectAction
              : l10n.groupEditSelectAction,
        ),
        if (siblings.length > 1)
          panelMenuItem(
            context: context,
            value: 'selectGroup',
            icon: Icons.select_all,
            label: l10n.groupEditSelectAllInGroupAction,
          ),
        const PopupMenuDivider(height: 9),
        ..._moveMenuItems(appState),
        const PopupMenuDivider(height: 9),
        panelMenuItem(
          context: context,
          value: 'removeFromLibrary',
          icon: Icons.delete_outline,
          label: l10n.removeFromLibrary,
          color: scheme.error,
        ),
      ],
    );
    if (action == null || !mounted) return;

    switch (action) {
      case 'select':
        setState(() => _selected.add(clickedTag));
        return;
      case 'deselect':
        setState(() => _selected.remove(clickedTag));
        return;
      case 'selectGroup':
        setState(() => _selected.addAll(siblings));
        return;
      case 'removeFromLibrary':
        await appState.removeCommonTags(targets);
        if (mounted) setState(() => _selected.removeAll(targets));
        return;
    }
    await _applyMoveAction(action, targets);
  }

  /// The "where to" half of both the chip menu and the bottom bar's move
  /// button: one entry per group, plus a new group and the way out.
  List<PopupMenuEntry<String>> _moveMenuItems(AppState appState) {
    final l10n = AppLocalizations.of(context)!;
    return [
      for (final group in appState.tagGroups)
        panelMenuItem(
          context: context,
          value: 'send:${group.id}',
          icon: Icons.circle,
          iconColor: Color(group.color),
          label: l10n.sendToGroup(group.name),
        ),
      panelMenuItem(
        context: context,
        value: 'new',
        icon: Icons.create_new_folder_outlined,
        label: l10n.sendToNewGroup,
      ),
      panelMenuItem(
        context: context,
        value: 'ungroup',
        icon: Icons.folder_off_outlined,
        label: l10n.removeFromGroup,
      ),
    ];
  }

  Future<void> _applyMoveAction(String action, List<String> targets) async {
    final appState = context.read<AppState>();
    String? groupId;
    if (action == 'ungroup') {
      groupId = null;
    } else if (action == 'new') {
      final input = await showTagGroupDialog(context);
      if (input == null) return;
      groupId = (await appState.createTagGroup(input.name, input.color)).id;
    } else if (action.startsWith('send:')) {
      groupId = action.substring('send:'.length);
    } else {
      return;
    }
    await appState.moveTagsToGroup(targets, groupId);
    if (mounted) setState(() => _selected.removeAll(targets));
  }

  /// Arrow reorder: arms the slide animation for exactly this order change.
  void _reorderGroup(TagGroup group, int delta) {
    setState(() => _reorderTick++);
    context.read<AppState>().reorderTagGroup(group.id, delta);
  }

  // --- Organize mode ------------------------------------------------------

  /// The selection in library order, so a batch operation is stable regardless
  /// of the order the user clicked in.
  List<String> _selectionInOrder(AppState appState) =>
      appState.commonTags.where(_selected.contains).toList();

  void _onChipTap(EditorSession session, String tag) {
    if (!_organizeMode) {
      session.toggleTag(tag);
      return;
    }
    final shift = HardwareKeyboard.instance.isShiftPressed;

    setState(() => _selection.toggle(tag, shift: shift));
  }

  void _onChipContextMenu(Offset position, String tag) {
    if (_organizeMode) {
      final targets = _selected.contains(tag)
          ? _selectionInOrder(context.read<AppState>())
          : [tag];
      _showSendMenu(position, tag, targets);
    } else {
      _showTagMenu(context, position, tag);
    }
  }

  /// What a chip drags: the whole selection when the dragged tag is part of
  /// it, otherwise just that tag — the same rule the context menu follows.
  TagDrag _dragPayload(String tag) {
    if (!_selected.contains(tag)) return TagDrag([tag]);
    return TagDrag(_selectionInOrder(context.read<AppState>()));
  }

  Future<void> _onDropOnGroup(String? groupId, TagDrag drag) async {
    await context.read<AppState>().moveTagsToGroup(drag.tags, groupId);
    if (mounted) setState(() => _selected.removeAll(drag.tags));
  }

  Future<void> _showMoveMenu(BuildContext buttonContext) async {
    final appState = context.read<AppState>();
    final targets = _selectionInOrder(appState);
    if (targets.isEmpty) return;
    final box = buttonContext.findRenderObject()! as RenderBox;
    final action = await showPanelContextMenu<String>(
      context: context,
      // Anchored above the button: the bar sits at the bottom of the panel
      // and a menu dropping down would open off-screen.
      position: box.localToGlobal(Offset.zero),
      items: _moveMenuItems(appState),
    );
    if (action == null || !mounted) return;
    await _applyMoveAction(action, targets);
  }

  Future<void> _mergeSelection() async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    final ops = context.read<TagOps>();
    final dataset = context.read<DatasetState>();
    final targets = _selectionInOrder(appState);
    if (targets.length < 2) return;

    final input = await showMergeTagsDialog(
      context,
      tags: targets,
      canRewriteCaptions: dataset.scopedFiles.isNotEmpty,
    );
    if (input == null || !mounted) return;

    await appState.mergeCommonTags(targets, input.target);
    if (mounted) setState(() => _selected.removeAll(targets));
    if (!input.rewriteCaptions) return;

    final result = await ops.mergeEverywhere(
      targets,
      input.target,
      label: l10n.opMergeLabel(input.target),
    );
    if (!mounted) return;
    if (result.failures.isNotEmpty) {
      _dialogs.snack(l10n.importFailedMsg(result.failures.first.error));
    } else {
      _dialogs.snack(l10n.mergeTagsSummary(input.target, result.changed));
    }
  }

  Future<void> _deleteSelection() async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    final targets = _selectionInOrder(appState);
    if (targets.isEmpty) return;
    if (!await _dialogs.confirm(
      title: l10n.organizeDelete,
      message: l10n.organizeDeleteConfirm(targets.length),
    )) {
      return;
    }
    await appState.removeCommonTags(targets);
    if (mounted) setState(() => _selected.removeAll(targets));
  }

  void _setOrganizeMode(bool value) {
    setState(() {
      _organizeMode = value;
      if (!value) {
        _selection.clear();
      }
    });
  }

  // --- Build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // The inactive tab contributes nothing — and, crucially, watches
    // nothing: returning before the watch() calls drops this element's
    // provider subscriptions, so caption keystrokes and library edits no
    // longer rebuild (and the IndexedStack no longer lays out) a tab the
    // user cannot see.
    if (!widget.active) {
      // The wraps are disposed. A fresh wrap starts at zero hidden chips
      // and will only report a change if its new contents overflow.
      _selection.resetLayout();
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final appState = context.watch<AppState>();
    final session = context.watch<EditorSession>();
    // The cached list identity only moves when captions change, so this does
    // not rebuild the library on every gallery selection.
    final datasetTags = context.select<DatasetState, List<DatasetTag>>(
      (s) => s.datasetTags,
    );
    // Registers a dependency on the glossary scope so a translation edit
    // re-runs the filter below. The values themselves come off AppState,
    // which is the same service and answers in every display mode — a user
    // who turned glosses *off* still expects to find a tag by its Chinese
    // name. (Null outside the app shell, e.g. in widget tests.)
    TagGlossScope.maybeOf(context);
    final commonTags = appState.commonTags;
    final result = LibraryFilter(
      appState: appState,
      session: session,
      datasetTags: datasetTags,
      query: _filter,
      status: _status,
      datasetOnly: _datasetOnly,
    );
    final sections = result.sections;
    _selection.updateSections(
      sections,
      isCollapsed: appState.isTagGroupCollapsed,
    );

    final sectionIds = [
      for (final (group, _) in sections) group?.id ?? kUngroupedSectionId,
    ];
    final allCollapsed =
        sectionIds.isNotEmpty && sectionIds.every(appState.isTagGroupCollapsed);
    final ungrouped = appState.ungroupedTags;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Filter and actions share one band: the tab above already names
        // this view and carries its count, so a separate title row would be
        // a second header saying the same thing.
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 6),
          child: Row(
            children: [
              Expanded(
                child: PanelSearchField(
                  hint: l10n.filterTagsHint,
                  controller: _filterController,
                  focusNode: widget.filterFocusNode,
                  onChanged: (value) => setState(() => _filter = value),
                  padding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(width: 4),
              PanelIconButton(
                icon: Icons.add,
                tooltip: l10n.addTagsTitle,
                size: 16,
                hitSize: 28,
                onPressed: _dialogs.showAddDialog,
              ),
              PanelIconButton(
                icon: Icons.create_new_folder_outlined,
                tooltip: l10n.newGroupTitle,
                size: 16,
                hitSize: 28,
                onPressed: _dialogs.createGroup,
              ),
              PanelIconButton(
                icon: allCollapsed ? Icons.unfold_more : Icons.unfold_less,
                tooltip: allCollapsed
                    ? l10n.libraryExpandAllTooltip
                    : l10n.libraryCollapseAllTooltip,
                size: 16,
                hitSize: 28,
                onPressed: sectionIds.isEmpty
                    ? null
                    : () => appState.setAllTagGroupsCollapsed(
                        sectionIds,
                        collapsed: !allCollapsed,
                      ),
              ),
              // The dictionary is one click from wherever tags are on screen,
              // carrying whatever the user has typed into the filter: the
              // moment a tag's meaning is unclear is the moment they are
              // looking at it.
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
                icon: Icons.checklist,
                tooltip: l10n.groupEditModeTooltip,
                size: 16,
                hitSize: 28,
                color: _organizeMode ? scheme.primary : null,
                onPressed: () => _setOrganizeMode(!_organizeMode),
              ),
              // Import/export/clear live in an overflow menu; the Builder
              // provides the button's own context to anchor the popup.
              Builder(
                builder: (buttonContext) => PanelIconButton(
                  icon: Icons.more_horiz,
                  tooltip: l10n.moreActionsTooltip,
                  size: 16,
                  hitSize: 28,
                  onPressed: () => _dialogs.showMoreMenu(buttonContext),
                ),
              ),
            ],
          ),
        ),
        // The browse controls stay up while organizing: a filter narrows what
        // the batch actions can reach, and one that is active but invisible is
        // how a selection ends up smaller — or larger — than it looked.
        LibraryBrowseControls(
          status: _status,
          onStatusChanged: (value) => setState(() => _status = value),
          usedCount: result.usedCount,
          unusedCount: commonTags.length - result.usedCount,
          newCount: result.newCount,
          allCount: commonTags.length,
          datasetOnly: _datasetOnly,
          onDatasetOnlyChanged: (value) => setState(() => _datasetOnly = value),
          hiddenByDataset: result.hiddenByDataset,
          datasetLoaded: datasetTags.isNotEmpty,
        ),
        if (_organizeMode)
          LibraryOrganizeHeader(
            selected: _selected.length,
            onDone: () => _setOrganizeMode(false),
          ),
        Expanded(
          child: Container(
            // A faint wash while organizing — a reminder that a click here
            // selects instead of applying to the current image, since the
            // chips themselves keep the same pill shape either way.
            decoration: _organizeMode
                ? BoxDecoration(
                    color: scheme.primary.withAlpha(10),
                    border: Border(
                      top: BorderSide(color: scheme.primary.withAlpha(60)),
                    ),
                  )
                : null,
            child: sections.isEmpty && result.newTags.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        result.narrowed && commonTags.isNotEmpty
                            ? l10n.libraryNoMatches
                            : l10n.libraryEmpty,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: semantic.muted),
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _SectionLabel(
                                text: _organizeMode
                                    ? l10n.organizeHint
                                    : l10n.libraryBrowseHint,
                                color: _organizeMode ? scheme.primary : null,
                              ),
                              // Sections are single keyed children so a
                              // reorder slides them to their new position.
                              AnimatedReorderColumn(
                                reorderToken: _reorderTick,
                                children: [
                                  for (final (group, tags) in sections)
                                    LibraryGroupSection(
                                      key: ValueKey(
                                        group?.id ?? kUngroupedSectionId,
                                      ),
                                      group: group,
                                      tags: tags,
                                      session: session,
                                      appState: appState,
                                      organizeMode: _organizeMode,
                                      selected: _selected,
                                      expanded: _expanded.contains(
                                        group?.id ?? kUngroupedSectionId,
                                      ),
                                      onHiddenChanged: (n) =>
                                          _selection.reportHidden(
                                            group?.id ?? kUngroupedSectionId,
                                            n,
                                          ),
                                      onToggleExpanded: () => setState(() {
                                        final id =
                                            group?.id ?? kUngroupedSectionId;
                                        if (!_expanded.remove(id)) {
                                          _expanded.add(id);
                                        }
                                      }),
                                      isFirstGroup:
                                          group != null &&
                                          group.id ==
                                              appState.tagGroups.first.id,
                                      isLastGroup:
                                          group != null &&
                                          group.id ==
                                              appState.tagGroups.last.id,
                                      ungroupedCount: ungrouped.length,
                                      onChipTap: (tag) =>
                                          _onChipTap(session, tag),
                                      onChipContextMenu: _onChipContextMenu,
                                      dragPayload: _dragPayload,
                                      onDrop: _onDropOnGroup,
                                      onGroupMenu: _dialogs.showGroupMenu,
                                      onDeleteGroup:
                                          _dialogs.confirmDeleteGroup,
                                      onColorTap: _dialogs.showColorSwatches,
                                      onReorder: _reorderGroup,
                                      onAiGroup: () => showAiGroupingDialog(
                                        context,
                                        tags: ungrouped,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (result.newTags.isNotEmpty)
                          NewLibraryTags(newTags: result.newTags),
                      ],
                    ),
                  ),
          ),
        ),
        const Divider(),
        if (_organizeMode)
          LibraryOrganizeActionBar(
            selected: _selected.length,
            canMerge: _selected.length > 1,
            onMove: _showMoveMenu,
            onMerge: _mergeSelection,
            onDelete: _deleteSelection,
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _LegendItem(color: semantic.ok, label: l10n.legendApplied),
                _LegendItem(
                  color: semantic.muted,
                  label: l10n.legendNotApplied,
                ),
                _LegendItem(color: semantic.warn, label: l10n.legendNew),
              ],
            ),
          ),
      ],
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: color ?? context.semantic.muted,
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: context.semantic.muted),
        ),
      ],
    );
  }
}
