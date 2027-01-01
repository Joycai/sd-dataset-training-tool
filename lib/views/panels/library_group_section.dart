import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/tag_group.dart';
import '../../state/app_state.dart';
import '../../state/editor_session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/row_limited_wrap.dart';
import '../../widgets/tag_gloss.dart';
import 'library_controls.dart';

/// How many rows a collapsed group shows before it cuts to "+N more".
const int _groupRowCap = 2;

/// A tag selection in flight between a chip and a group header.
class TagDrag {
  const TagDrag(this.tags);

  final List<String> tags;
}

/// One collapsible group: header, then two rows of chips and a way to see
/// the rest.
class LibraryGroupSection extends StatelessWidget {
  const LibraryGroupSection({
    super.key,
    required this.group,
    required this.tags,
    required this.session,
    required this.appState,
    required this.organizeMode,
    required this.selected,
    required this.expanded,
    required this.onToggleExpanded,
    required this.onHiddenChanged,
    required this.isFirstGroup,
    required this.isLastGroup,
    required this.ungroupedCount,
    required this.onChipTap,
    required this.onChipContextMenu,
    required this.dragPayload,
    required this.onDrop,
    required this.onGroupMenu,
    required this.onDeleteGroup,
    required this.onColorTap,
    required this.onReorder,
    required this.onAiGroup,
  });

  final TagGroup? group;
  final List<String> tags;
  final EditorSession session;
  final AppState appState;
  final bool organizeMode;
  final Set<String> selected;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final ValueChanged<int> onHiddenChanged;
  final bool isFirstGroup;
  final bool isLastGroup;
  final int ungroupedCount;
  final ValueChanged<String> onChipTap;
  final void Function(Offset position, String tag) onChipContextMenu;
  final TagDrag Function(String tag) dragPayload;
  final Future<void> Function(String? groupId, TagDrag drag) onDrop;
  final void Function(Offset position, TagGroup group) onGroupMenu;
  final Future<void> Function(TagGroup group) onDeleteGroup;
  final void Function(Offset position, TagGroup group) onColorTap;
  final void Function(TagGroup group, int delta) onReorder;
  final VoidCallback onAiGroup;

  String get _id => group?.id ?? kUngroupedSectionId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final collapsed = appState.isTagGroupCollapsed(_id);
    // Usage counts the whole group, not the filtered slice: "6/9 used" is a
    // fact about the group, and a filter must not make it lie.
    final members = group?.tags ?? appState.ungroupedTags;
    final used = members.where(session.hasTag).length;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _GroupHeader(
            group: group,
            total: members.length,
            used: used,
            collapsed: collapsed,
            organizeMode: organizeMode,
            pendingUngrouped: group == null && ungroupedCount > 0,
            onToggleCollapsed: () =>
                appState.setTagGroupCollapsed(_id, !collapsed),
            onDropTags: (drag) => onDrop(group?.id, drag),
            onContextMenu: group == null
                ? null
                : (position) => onGroupMenu(position, group!),
            onDelete: group == null ? null : () => onDeleteGroup(group!),
            onColorTap: !organizeMode || group == null
                ? null
                : (position) => onColorTap(position, group!),
            // Arrows reorder within the full group list (a filter may hide
            // sections but the order is global) and disable at the ends.
            onMoveUp: !organizeMode || group == null || isFirstGroup
                ? null
                : () => onReorder(group!, -1),
            onMoveDown: !organizeMode || group == null || isLastGroup
                ? null
                : () => onReorder(group!, 1),
            onAiGroup: group == null && ungroupedCount > 0 ? onAiGroup : null,
          ),
          if (!collapsed) ...[
            const SizedBox(height: 7),
            if (tags.isEmpty && organizeMode)
              _DropPlaceholder(
                label: l10n.organizeDropHere,
                onDropTags: (drag) => onDrop(group?.id, drag),
              )
            else
              RowLimitedWrap(
                spacing: 7,
                runSpacing: 7,
                maxRuns: expanded ? null : _groupRowCap,
                onHiddenChanged: onHiddenChanged,
                overflowBuilder: (context, hidden) => _MoreChip(
                  label: l10n.libraryMoreTags(hidden),
                  onTap: onToggleExpanded,
                ),
                children: [
                  for (final tag in tags)
                    _DraggableChip(
                      tag: tag,
                      enabled: organizeMode,
                      payload: dragPayload,
                      child: _LibraryTagChip(
                        label: tag,
                        applied: session.hasTag(tag),
                        enabled: organizeMode || session.hasImage,
                        dotColor: group == null ? null : Color(group!.color),
                        selectionMode: organizeMode,
                        selected: selected.contains(tag),
                        onTap: () => onChipTap(tag),
                        onContextMenu: (position) =>
                            onChipContextMenu(position, tag),
                      ),
                    ),
                ],
              ),
            if (expanded && tags.isNotEmpty) ...[
              const SizedBox(height: 7),
              LibraryLinkButton(
                label: l10n.libraryShowLess,
                onTap: onToggleExpanded,
              ),
            ],
          ],
          if (collapsed) const SizedBox(height: 2),
          if (collapsed)
            Container(
              height: 1,
              color: semantic.line.withAlpha(120),
              margin: const EdgeInsets.only(top: 4),
            ),
        ],
      ),
    );
  }
}

/// Wraps a chip in a [Draggable] while organizing. Outside organize mode the
/// chip is returned untouched — a drag gesture there would fight the click
/// that applies a tag.
class _DraggableChip extends StatelessWidget {
  const _DraggableChip({
    required this.tag,
    required this.enabled,
    required this.payload,
    required this.child,
  });

  final String tag;
  final bool enabled;
  final TagDrag Function(String tag) payload;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return Draggable<TagDrag>(
      data: payload(tag),
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: _DragFeedback(count: payload(tag).tags.length, label: tag),
      childWhenDragging: Opacity(opacity: 0.35, child: child),
      child: child,
    );
  }
}

class _DragFeedback extends StatelessWidget {
  const _DragFeedback({required this.count, required this.label});

  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Transform.translate(
      // Just below and right of the pointer, so the drop target stays visible.
      offset: const Offset(8, 8),
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Text(
            count > 1 ? l10n.organizeSelectedCount(count) : label,
            style: TextStyle(fontSize: AppText.small, color: scheme.onPrimary),
          ),
        ),
      ),
    );
  }
}

/// The empty-group drop zone shown while organizing.
class _DropPlaceholder extends StatefulWidget {
  const _DropPlaceholder({required this.label, required this.onDropTags});

  final String label;
  final ValueChanged<TagDrag> onDropTags;

  @override
  State<_DropPlaceholder> createState() => _DropPlaceholderState();
}

class _DropPlaceholderState extends State<_DropPlaceholder> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    return DragTarget<TagDrag>(
      onWillAcceptWithDetails: (_) {
        setState(() => _over = true);
        return true;
      },
      onLeave: (_) => setState(() => _over = false),
      onAcceptWithDetails: (details) {
        setState(() => _over = false);
        widget.onDropTags(details.data);
      },
      builder: (context, _, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          color: _over ? scheme.primary.withAlpha(30) : Colors.transparent,
          border: Border.all(
            color: _over ? scheme.primary : semantic.warn.withAlpha(120),
          ),
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add, size: 11, color: semantic.warn),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                widget.label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppText.small, color: semantic.warn),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The "+N more" chip that opens a capped group.
class _MoreChip extends StatelessWidget {
  const _MoreChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
          decoration: BoxDecoration(
            border: Border.all(color: scheme.primary.withAlpha(110)),
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Text(
            label,
            style: TextStyle(fontSize: AppText.small, color: scheme.primary),
          ),
        ),
      ),
    );
  }
}

/// Section header inside the library card: fold chevron, color dot, group
/// name, count and usage. Real groups take a right-click menu (edit/delete);
/// ungrouped does not, but it does carry the AI filing action. In organize
/// mode real groups additionally expose quick controls: the color dot opens a
/// swatch picker and arrows move the section up/down. Every header is a drop
/// target — dragging a selection onto one is the fastest way to file it.
class _GroupHeader extends StatefulWidget {
  const _GroupHeader({
    required this.group,
    required this.total,
    required this.used,
    required this.collapsed,
    required this.organizeMode,
    required this.pendingUngrouped,
    required this.onToggleCollapsed,
    required this.onDropTags,
    this.onContextMenu,
    this.onDelete,
    this.onColorTap,
    this.onMoveUp,
    this.onMoveDown,
    this.onAiGroup,
  });

  final TagGroup? group;
  final int total;
  final int used;
  final bool collapsed;
  final bool organizeMode;

  /// Marks the ungrouped section as a backlog rather than a section like any
  /// other — it is the one bucket that is supposed to be empty.
  final bool pendingUngrouped;

  final VoidCallback onToggleCollapsed;
  final ValueChanged<TagDrag> onDropTags;
  final ValueChanged<Offset>? onContextMenu;

  /// Deletes the group (tags return to ungrouped); null for ungrouped,
  /// which cannot be deleted.
  final VoidCallback? onDelete;

  /// Organize mode only. [onColorTap] gets the tap position to anchor the
  /// swatch popup; the move callbacks are null at the ends of the list
  /// (arrow renders disabled).
  final ValueChanged<Offset>? onColorTap;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  final VoidCallback? onAiGroup;

  @override
  State<_GroupHeader> createState() => _GroupHeaderState();
}

class _GroupHeaderState extends State<_GroupHeader> {
  bool _dragOver = false;

  Widget _headerAction({
    required IconData icon,
    required String tooltip,
    VoidCallback? onTap,
    Color? color,
  }) {
    final semantic = context.semantic;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Icon(
            icon,
            size: 13,
            color: onTap == null
                ? semantic.muted.withAlpha(90)
                : (color ?? semantic.muted),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final group = widget.group;
    final editMode = widget.onColorTap != null;

    final dot = Container(
      width: editMode ? 11 : 9,
      height: editMode ? 11 : 9,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: group == null ? semantic.muted : Color(group.color),
        // A hairline ring hints that the dot became a control.
        border: editMode ? Border.all(color: semantic.line) : null,
      ),
    );

    final row = Row(
      children: [
        Icon(
          widget.collapsed ? Icons.chevron_right : Icons.expand_more,
          size: 15,
          color: semantic.muted,
        ),
        const SizedBox(width: 2),
        if (widget.onColorTap == null)
          dot
        else
          Tooltip(
            message: l10n.changeGroupColorTooltip,
            child: GestureDetector(
              onTapDown: (details) =>
                  widget.onColorTap!(details.globalPosition),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                // Padded hit zone; the visual dot stays small.
                child: Padding(padding: const EdgeInsets.all(2), child: dot),
              ),
            ),
          ),
        const SizedBox(width: 6),
        // Name, size and the group controls sit left; the Expanded is what
        // pushes the status cluster to the right edge without a Spacer
        // competing with the two texts for the same free space.
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  group?.name ?? l10n.ungroupedSection,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                    color: semantic.muted,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${widget.total}',
                style: monoStyle(context, size: 11, color: semantic.muted),
              ),
              if (editMode) ...[
                const SizedBox(width: 4),
                _headerAction(
                  icon: Icons.arrow_upward,
                  tooltip: l10n.moveGroupUpTooltip,
                  onTap: widget.onMoveUp,
                ),
                _headerAction(
                  icon: Icons.arrow_downward,
                  tooltip: l10n.moveGroupDownTooltip,
                  onTap: widget.onMoveDown,
                ),
              ],
              if (widget.onDelete != null) ...[
                const SizedBox(width: 2),
                _headerAction(
                  icon: Icons.delete_outline,
                  tooltip: l10n.deleteGroupMenu,
                  onTap: widget.onDelete,
                ),
              ],
            ],
          ),
        ),
        if (widget.onAiGroup != null)
          _headerAction(
            icon: Icons.auto_awesome,
            tooltip: l10n.aiGroupButton,
            color: scheme.primary,
            onTap: widget.onAiGroup,
          ),
        if (widget.pendingUngrouped)
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(width: 4),
                Icon(
                  Icons.warning_amber_rounded,
                  size: 12,
                  color: semantic.warn.withAlpha(190),
                ),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    l10n.libraryUngroupedPending,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppText.small,
                      color: semantic.warn,
                    ),
                  ),
                ),
              ],
            ),
          )
        // Organize mode trades the usage note for the reorder and delete
        // controls: at the 200px minimum width both do not fit, and while
        // filing groups the current image is not what you are looking at.
        else if (widget.total > 0 && !editMode)
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text(
                l10n.libraryGroupUsage(widget.used, widget.total),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppText.small,
                  color: widget.used > 0 ? semantic.ok : semantic.muted,
                ),
              ),
            ),
          ),
      ],
    );

    // The whole header row folds the section; the controls inside it swallow
    // their own taps, so the chevron is a hint rather than the only hit area.
    final Widget content = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onToggleCollapsed,
        onSecondaryTapDown: widget.onContextMenu == null
            ? null
            : (details) => widget.onContextMenu!(details.globalPosition),
        onLongPressStart: widget.onContextMenu == null
            ? null
            : (details) => widget.onContextMenu!(details.globalPosition),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          decoration: BoxDecoration(
            color: _dragOver ? scheme.primary.withAlpha(40) : null,
            border: Border.all(
              color: _dragOver ? scheme.primary : Colors.transparent,
            ),
            borderRadius: BorderRadius.circular(AppRadii.input),
          ),
          child: row,
        ),
      ),
    );

    return DragTarget<TagDrag>(
      onWillAcceptWithDetails: (_) {
        setState(() => _dragOver = true);
        return true;
      },
      onLeave: (_) => setState(() => _dragOver = false),
      onAcceptWithDetails: (details) {
        setState(() => _dragOver = false);
        widget.onDropTags(details.data);
      },
      builder: (context, _, _) => content,
    );
  }
}

class _LibraryTagChip extends StatelessWidget {
  const _LibraryTagChip({
    required this.label,
    required this.applied,
    required this.enabled,
    required this.onTap,
    required this.onContextMenu,
    this.dotColor,
    this.selectionMode = false,
    this.selected = false,
  });

  final String label;
  final bool applied;
  final bool enabled;
  final VoidCallback onTap;
  final ValueChanged<Offset> onContextMenu;

  /// Group color dot shown before the label; null for ungrouped tags.
  final Color? dotColor;

  /// Organize mode: [selected] drives the accent highlight and the applied
  /// state is not shown (selection is about the library, not the image).
  final bool selectionMode;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    final Color borderColor;
    final Color bgColor;
    final Color textColor;
    if (selectionMode && selected) {
      borderColor = scheme.primary;
      bgColor = Color.alphaBlend(scheme.primary.withAlpha(38), semantic.panel);
      textColor = scheme.onSurface;
    } else if (!selectionMode && applied) {
      borderColor = semantic.ok.withAlpha(115);
      bgColor = Color.alphaBlend(semantic.ok.withAlpha(38), semantic.panel);
      textColor = scheme.onSurface;
    } else {
      borderColor = semantic.line;
      bgColor = semantic.raised;
      // Unapplied tags are inventory, not state: muted ink keeps the applied
      // ones readable as the foreground.
      textColor = semantic.muted;
    }

    // Disabled chips dim to 55%, mixed into the colours rather than applied
    // with an Opacity widget: with no image selected every chip in the
    // library is disabled at once, and one saveLayer per chip across a few
    // hundred chips cost the raster thread ~10 ms a frame at 4K.
    Color ink(Color color) => enabled
        ? color
        : dimDisabled(color, backdrop: semantic.panel, over: bgColor);
    final fillColor = enabled
        ? bgColor
        : dimDisabled(bgColor, backdrop: semantic.panel);

    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
      decoration: BoxDecoration(
        color: fillColor,
        border: Border.all(color: ink(borderColor)),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selectionMode) ...[
            // A checkbox, not a checkmark: unlike "applied", "selected" has
            // no colored fill of its own to lean on, so the unselected state
            // needs its own glyph rather than just omitting one.
            Icon(
              selected ? Icons.check_box : Icons.check_box_outline_blank,
              size: 12,
              color: ink(selected ? scheme.primary : semantic.muted),
            ),
            const SizedBox(width: 4),
          ] else if (applied) ...[
            Icon(Icons.check, size: 10, color: ink(semantic.ok)),
            const SizedBox(width: 4),
          ],
          if (dotColor != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ink(dotColor!),
              ),
            ),
            const SizedBox(width: 5),
          ],
          // Flexible, not bare: a tag long enough to outrun the panel would
          // otherwise paint overflow stripes across a column the user cannot
          // widen past 480px. The gloss beside it is capped for the same
          // reason.
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppText.small, color: ink(textColor)),
            ),
          ),
          TagGlossLabel(label, color: ink(semantic.muted)),
        ],
      ),
    );

    return GestureDetector(
      onTap: enabled ? onTap : null,
      onSecondaryTapDown: (details) => onContextMenu(details.globalPosition),
      onLongPressStart: (details) => onContextMenu(details.globalPosition),
      child: withTagGlossTooltip(
        context: context,
        tag: label,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          child: chip,
        ),
      ),
    );
  }
}
