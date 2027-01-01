import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:reorderable_grid_view/reorderable_grid_view.dart';

import '../../l10n/app_localizations.dart';
import '../../models/caption_type.dart';
import '../../state/ai_tagger_state.dart';
import '../../state/app_state.dart';
import '../../state/dataset_state.dart';
import '../../state/editor_session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/panel_widgets.dart';
import '../../widgets/tag_autocomplete_field.dart';
import '../../widgets/tag_gloss.dart';
import 'tag_context_menu.dart';

/// The structured tab shares its draft and focus with the panel so switching
/// through the text or compare tab preserves an unfinished addition.
class CaptionItemsView extends StatelessWidget {
  const CaptionItemsView({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.sortMode,
    required this.onToggleSort,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sortMode;
  final VoidCallback onToggleSort;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<EditorSession>();
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    if (session.format == CaptionFormat.prose) {
      return _buildSentencesView(context, session, l10n, semantic);
    }
    return _buildTagsView(
      context,
      session,
      context.watch<AiTaggerState>(),
      l10n,
      semantic,
    );
  }

  Future<void> _editTag(
    BuildContext context,
    EditorSession session,
    int index,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final prose = session.format == CaptionFormat.prose;
    final target = session.captionTarget;
    final original = session.tags[index];
    var draft = original;
    final newValue = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(prose ? l10n.editSentenceTitle : l10n.editTagTitle),
        content: TextFormField(
          initialValue: draft,
          onChanged: (value) => draft = value,
          autofocus: true,
          // A sentence needs room to be read while it is edited; a tag is a
          // single line by nature.
          maxLines: prose ? 4 : 1,
          minLines: prose ? 2 : 1,
          onFieldSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(draft),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    // A reload or a background rewrite can replace the row while the
    // dialog is open. Never apply its old index to a different target.
    if (newValue == null ||
        !context.mounted ||
        session.captionTarget != target ||
        index >= session.tags.length ||
        session.tags[index] != original) {
      return;
    }
    session.replaceTagAt(index, newValue);
  }

  /// Right-click on a tag: what danbooru knows about it, plus the actions
  /// that only make sense for a tag actually on the current image. The
  /// dataset-wide filter is optional — this panel is exercised in isolation
  /// by tests that never provide a [DatasetState].
  Future<void> _showTagLinks(
    BuildContext context,
    String tag,
    Offset globalPosition,
  ) async {
    final appState = context.read<AppState>();
    final dataset = context.read<DatasetState?>();
    final session = context.read<EditorSession>();
    final action = await showPanelContextMenu<TagMenuAction>(
      context: context,
      position: globalPosition,
      items: buildTagMenuItems(
        context,
        tag: tag,
        dictionary: appState.tagDictionary,
        anchorActive: session.anchorTag == tag,
        inLibrary: appState.commonTags.contains(tag),
        sections: TagMenuSections(
          filter: dataset != null,
          currentImage: true,
          addToLibrary: true,
        ),
      ),
    );
    if (!context.mounted) return;
    if (await handleTagMenuAction(context, action, tag)) return;
    switch (action) {
      case TagMenuAction.filterInclude:
        dataset?.setTagFilter(tag, exclude: false);
      case TagMenuAction.filterExclude:
        dataset?.setTagFilter(tag, exclude: true);
      case TagMenuAction.removeFromImage:
        session.removeTag(tag);
      case TagMenuAction.setAnchor:
        session.setAnchorTag(tag);
      case TagMenuAction.clearAnchor:
        session.setAnchorTag(null);
      case TagMenuAction.addToLibrary:
        await appState.addCommonTags([tag]);
      default:
        break;
    }
  }

  Widget _buildTagsView(
    BuildContext context,
    EditorSession session,
    AiTaggerState ai,
    AppLocalizations l10n,
    AppSemanticColors semantic,
  ) {
    // Anima Tag: the chips are the tags only. The natural-language part is a
    // sentence, not a tag — as a chip it was draggable into the middle of the
    // tag list, edited through the tag dialog and counted as a tag, which is
    // exactly what the format says it is not.
    final tags = session.captionTags;
    final appState = context.watch<AppState>();

    return Column(
      children: [
        Expanded(
          child: tags.isEmpty
              ? Center(
                  child: Text(
                    l10n.noTagsYet,
                    style: TextStyle(fontSize: 12.5, color: semantic.muted),
                  ),
                )
              // A flowing wrap, not a grid: chips size to their tag, so long
              // tags stop being truncated to a fixed cell width. Reordering
              // hit-tests the real chip boxes (same pattern as the compare
              // view's left column).
              : ReorderableWrapperWidget(
                  onReorder: session.reorderTag,
                  dragWidgetBuilder: tagDragProxy,
                  // Sort mode: drag starts immediately instead of after a
                  // long press. Null keeps the package's long-press default.
                  dragStartDelay: sortMode ? Duration.zero : null,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final (index, tag) in tags.indexed)
                          // Tags are de-duplicated on parse, so the tag itself
                          // is a stable key across reorders.
                          ReorderableItemView(
                            key: ValueKey(tag),
                            index: index,
                            // The trailing holder anchors insertion after this
                            // tag; new tags from any source land there. In
                            // sort mode the immediate drag recognizer swallows
                            // its taps, so it is display-only there.
                            child: AnchorableTag(
                              active: session.anchorTag == tag,
                              tooltip: l10n.tagAnchorHolderTooltip,
                              onToggle: () => session.setAnchorTag(
                                session.anchorTag == tag ? null : tag,
                              ),
                              child: _TagChip(
                                label: tag,
                                sortMode: sortMode,
                                groupColor: appState.groupOfTag(tag)?.color,
                                onTap: () => _editTag(context, session, index),
                                onDelete: () => session.removeTag(tag),
                                onContextMenu: (position) =>
                                    _showTagLinks(context, tag, position),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        if (session.format == CaptionFormat.animaTag) ...[
          Container(height: 1, color: semantic.line),
          _DescriptionField(
            value: session.description,
            onChanged: session.setDescription,
          ),
        ],
        Container(height: 1, color: semantic.line),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
          child: Row(
            children: [
              Expanded(
                child: TagAutocompleteField(
                  controller: controller,
                  focusNode: focusNode,
                  dictionary: context.read<AppState>().tagDictionary,
                  // Completions come out spelled the way this user's AI
                  // suggestions already are — one setting, not two.
                  insertStyle: TagInsertStyle(
                    underscoreToSpaces: ai.underscoreToSpaces,
                    escapeParentheses: ai.escapeParentheses,
                  ),
                  style: const TextStyle(fontSize: AppText.secondary),
                  // Borderless: the hairline above already separates this
                  // row, and a boxed field inside a panel footer reads as a
                  // second frame.
                  decoration: InputDecoration(
                    hintText: l10n.addTagHint,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    prefixIcon: Icon(
                      Icons.add,
                      size: 15,
                      color: semantic.muted,
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 26,
                      minHeight: 26,
                    ),
                  ),
                  onSubmitted: (value) {
                    session.addTagsFromInput(value);
                    controller.clear();
                    focusNode.requestFocus();
                  },
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.drag_indicator, size: 16),
                tooltip: l10n.tagSortModeTooltip,
                isSelected: sortMode,
                color: semantic.muted,
                selectedIcon: Icon(
                  Icons.drag_indicator,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                padding: EdgeInsets.zero,
                onPressed: onToggleSort,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The prose counterpart of the tag grid: one row per sentence instead of
  /// chips. A sentence is too long to read in a chip and too long to wrap
  /// beside its neighbours, so the segments stack, keep their punctuation on
  /// screen, and stay individually editable, reorderable and removable —
  /// which is what the raw text tab cannot offer.
  Widget _buildSentencesView(
    BuildContext context,
    EditorSession session,
    AppLocalizations l10n,
    AppSemanticColors semantic,
  ) {
    return Column(
      children: [
        Expanded(
          child: session.tags.isEmpty
              ? Center(
                  child: Text(
                    l10n.noSentencesYet,
                    style: TextStyle(fontSize: 12.5, color: semantic.muted),
                  ),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  buildDefaultDragHandles: false,
                  itemCount: session.tags.length,
                  // onReorderItem, not onReorder: it hands over the index the
                  // item actually lands on, which is what reorderTag wants.
                  onReorderItem: session.reorderTag,
                  itemBuilder: (context, index) {
                    final sentence = session.tags[index];
                    return _SentenceRow(
                      // Keyed by position, not by text: a paragraph may say
                      // the same thing twice (parseSentenceText keeps both),
                      // and two rows sharing a ValueKey let the list mix up
                      // which one is being dragged or hovered.
                      key: ValueKey(index),
                      index: index,
                      text: sentence,
                      onTap: () => _editTag(context, session, index),
                      // By index, not by value: removeTag would take both
                      // copies of a repeated sentence for this one click.
                      onDelete: () => session.removeSentenceAt(index),
                    );
                  },
                ),
        ),
        Container(height: 1, color: semantic.line),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            style: const TextStyle(fontSize: AppText.secondary),
            decoration: InputDecoration(
              hintText: l10n.addSentenceHint,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              prefixIcon: Icon(Icons.add, size: 15, color: semantic.muted),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 26,
                minHeight: 26,
              ),
            ),
            onSubmitted: (value) {
              session.addTagsFromInput(value);
              controller.clear();
              focusNode.requestFocus();
            },
          ),
        ),
      ],
    );
  }
}

/// One sentence of a prose caption: the text, a drag handle and a delete.
class _SentenceRow extends StatefulWidget {
  const _SentenceRow({
    super.key,
    required this.index,
    required this.text,
    required this.onTap,
    required this.onDelete,
  });

  final int index;
  final String text;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  State<_SentenceRow> createState() => _SentenceRowState();
}

class _SentenceRowState extends State<_SentenceRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card),
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
            decoration: BoxDecoration(
              color: semantic.raised,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(
                color: _hovered
                    ? scheme.primary.withValues(alpha: 0.35)
                    : semantic.line,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ReorderableDragStartListener(
                  index: widget.index,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
                      child: Icon(
                        Icons.drag_indicator,
                        size: 15,
                        color: semantic.muted,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    child: Text(
                      widget.text,
                      style: const TextStyle(fontSize: 13, height: 1.45),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                // Revealed on hover like the tag chip's own delete: a row per
                // sentence with a permanent × reads as a list of warnings.
                Opacity(
                  opacity: _hovered ? 1 : 0,
                  child: IconButton(
                    icon: const Icon(Icons.close, size: 14),
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).deleteButtonTooltip,
                    color: semantic.muted,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 26,
                      minHeight: 26,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: _hovered ? widget.onDelete : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The Anima Tag caption's natural-language part, edited as prose in its own
/// strip under the tag grid.
///
/// Its controller is local so typing does not rebuild the tag grid on every
/// keystroke; [didUpdateWidget] pulls in changes that came from elsewhere (a
/// new image, an undo, an assistant write) and leaves the text alone while
/// the field has focus, so a background write cannot move the caret.
class _DescriptionField extends StatefulWidget {
  const _DescriptionField({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_DescriptionField> createState() => _DescriptionFieldState();
}

class _DescriptionFieldState extends State<_DescriptionField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );
  final FocusNode _focus = FocusNode();

  @override
  void didUpdateWidget(_DescriptionField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text && !_focus.hasFocus) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Tooltip(
            message: l10n.captionDescriptionTooltip,
            waitDuration: const Duration(milliseconds: 600),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.subject, size: 13, color: scheme.primary),
                const SizedBox(width: 5),
                Text(
                  l10n.captionDescriptionLabel,
                  style: TextStyle(
                    fontSize: AppText.small,
                    color: semantic.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _controller,
            focusNode: _focus,
            minLines: 2,
            maxLines: 3,
            style: const TextStyle(fontSize: 13, height: 1.45),
            decoration: InputDecoration(
              isDense: true,
              hintText: l10n.captionDescriptionHint,
              hintStyle: TextStyle(
                fontSize: AppText.secondary,
                color: semantic.muted,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
            ),
            onChanged: widget.onChanged,
          ),
        ],
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    required this.onTap,
    required this.onDelete,
    required this.onContextMenu,
    this.sortMode = false,
    this.groupColor,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  /// Right-click, with the global tap position for menu placement. Kept
  /// outside the sort-mode branch below: looking a tag up is useful whether
  /// or not the chip is currently draggable.
  final ValueChanged<Offset> onContextMenu;

  /// Sort mode: the chip is drag-only — no tap-to-edit, and the delete
  /// button is replaced by a drag handle (immediate drag would swallow the
  /// taps anyway).
  final bool sortMode;

  /// ARGB tint from the tag's library group; null keeps the default look.
  final int? groupColor;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final tint = groupColor == null ? null : Color(groupColor!);
    // Intrinsic width: the chip is as wide as its tag, which is what makes
    // the wrap readable at a glance.
    final body = Container(
      padding: const EdgeInsets.fromLTRB(10, 3, 7, 3),
      decoration: BoxDecoration(
        color: tint == null
            ? semantic.raised
            : Color.alphaBlend(tint.withAlpha(33), semantic.raised),
        border: Border.all(color: tint?.withAlpha(153) ?? semantic.line),
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: AppText.secondary)),
          // Display only — the gloss is never part of the tag, and everything
          // that writes a caption reads `label`.
          TagGlossLabel(label),
          const SizedBox(width: 6),
          if (sortMode)
            Icon(Icons.drag_indicator, size: 12, color: semantic.muted)
          else
            InkWell(
              onTap: onDelete,
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: Icon(Icons.close, size: 12, color: semantic.muted),
            ),
        ],
      ),
    );

    return GestureDetector(
      onSecondaryTapUp: (details) => onContextMenu(details.globalPosition),
      child: withTagGlossTooltip(
        context: context,
        tag: label,
        child: sortMode
            ? MouseRegion(cursor: SystemMouseCursors.grab, child: body)
            : InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppRadii.control),
                child: body,
              ),
      ),
    );
  }
}
