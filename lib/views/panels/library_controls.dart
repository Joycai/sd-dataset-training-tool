import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../state/library_filter.dart';
import '../../theme/app_theme.dart';
import '../../widgets/panel_widgets.dart';

/// The browse-state band: status filter over the current image, plus the
/// dataset-scope switch.
class LibraryBrowseControls extends StatelessWidget {
  const LibraryBrowseControls({
    super.key,
    required this.status,
    required this.onStatusChanged,
    required this.allCount,
    required this.usedCount,
    required this.unusedCount,
    required this.newCount,
    required this.datasetOnly,
    required this.onDatasetOnlyChanged,
    required this.hiddenByDataset,
    required this.datasetLoaded,
  });

  final LibraryStatus status;
  final ValueChanged<LibraryStatus> onStatusChanged;
  final int allCount;
  final int usedCount;
  final int unusedCount;
  final int newCount;
  final bool datasetOnly;
  final ValueChanged<bool> onDatasetOnlyChanged;
  final int hiddenByDataset;
  final bool datasetLoaded;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              _StatusPill(
                label: '${l10n.libraryStatusAll} $allCount',
                selected: status == LibraryStatus.all,
                onTap: () => onStatusChanged(LibraryStatus.all),
              ),
              _StatusPill(
                label: '${l10n.libraryStatusUsed} $usedCount',
                selected: status == LibraryStatus.used,
                accent: semantic.ok,
                onTap: () => onStatusChanged(LibraryStatus.used),
              ),
              _StatusPill(
                label: '${l10n.libraryStatusUnused} $unusedCount',
                selected: status == LibraryStatus.unused,
                onTap: () => onStatusChanged(LibraryStatus.unused),
              ),
              _StatusPill(
                label: '${l10n.libraryStatusNew} $newCount',
                selected: status == LibraryStatus.fresh,
                // The same amber the new-tag chips use: "new" means the same
                // thing in both places.
                accent: semantic.warn,
                onTap: () => onStatusChanged(LibraryStatus.fresh),
              ),
            ],
          ),
          if (datasetLoaded) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                AppSwitch(value: datasetOnly, onChanged: onDatasetOnlyChanged),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    l10n.libraryDatasetOnly,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppText.small,
                      color: semantic.muted,
                    ),
                  ),
                ),
                if (datasetOnly && hiddenByDataset > 0) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.libraryDatasetOnlyHidden(hiddenByDataset),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppText.small,
                        color: semantic.muted.withAlpha(170),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One filter pill. [accent] tints the selected fill for the two states that
/// already have a color elsewhere in the panel.
class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.accent,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = context.semantic;
    final tint = accent ?? scheme.primary;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
            color: selected
                ? Color.alphaBlend(tint.withAlpha(45), semantic.panel)
                : Colors.transparent,
            border: Border.all(
              color: selected ? tint.withAlpha(150) : semantic.line,
            ),
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppText.small,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? (accent ?? scheme.onSurface) : semantic.muted,
            ),
          ),
        ),
      ),
    );
  }
}

/// The strip that replaces the browse controls while organizing.
class LibraryOrganizeHeader extends StatelessWidget {
  const LibraryOrganizeHeader({
    super.key,
    required this.selected,
    required this.onDone,
  });

  final int selected;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final semantic = context.semantic;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 8, 6),
      child: Row(
        children: [
          Icon(Icons.checklist, size: 14, color: scheme.primary),
          const SizedBox(width: 6),
          // Both texts ellipsize: at the 200px minimum panel width the mode
          // name and the selection count together outrun the row, and "Done"
          // is the one thing that must never be pushed off the edge.
          Flexible(
            child: Text(
              l10n.organizeModeTitle,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppText.secondary,
                fontWeight: FontWeight.w600,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              l10n.organizeSelectedCount(selected),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppText.small, color: semantic.muted),
            ),
          ),
          const Spacer(),
          LibraryLinkButton(label: l10n.organizeModeDone, onTap: onDone),
        ],
      ),
    );
  }
}

/// Move / merge / delete, disabled until something is selected.
class LibraryOrganizeActionBar extends StatelessWidget {
  const LibraryOrganizeActionBar({
    super.key,
    required this.selected,
    required this.canMerge,
    required this.onMove,
    required this.onMerge,
    required this.onDelete,
  });

  final int selected;
  final bool canMerge;
  final ValueChanged<BuildContext> onMove;
  final VoidCallback onMerge;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final enabled = selected > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Builder(
              builder: (buttonContext) => FilledButton(
                onPressed: enabled ? () => onMove(buttonContext) : null,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  l10n.organizeMoveToGroup,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: AppText.small),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 3,
            child: OutlinedButton(
              // Merging one tag into itself is a no-op, so the button waits
              // for a second selection rather than opening a dialog that can
              // only be cancelled.
              onPressed: canMerge ? onMerge : null,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(
                l10n.organizeMergeInto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppText.small),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 2,
            child: OutlinedButton(
              onPressed: enabled ? onDelete : null,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
                foregroundColor: scheme.error,
                side: BorderSide(color: scheme.error.withAlpha(120)),
              ),
              child: Text(
                l10n.organizeDelete,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppText.small),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Accent text action — the "全部入库" style link in section headers.
class LibraryLinkButton extends StatelessWidget {
  const LibraryLinkButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Text(
          label,
          style: TextStyle(
            fontSize: AppText.small,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
