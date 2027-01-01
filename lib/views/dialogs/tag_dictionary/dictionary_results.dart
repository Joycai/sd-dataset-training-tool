import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/tag_dictionary.dart';
import '../../../state/dictionary_browser.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/tag_text.dart';
import 'dictionary_controls.dart';

class DictionaryResults extends StatelessWidget {
  const DictionaryResults({
    super.key,
    required this.rows,
    required this.selected,
    required this.datasetOnly,
    required this.filter,
    required this.query,
    required this.onSelect,
    required this.onCollect,
    required this.onMenu,
  });
  final List<DictionaryRow> rows;
  final String? selected;
  final bool datasetOnly;
  final DictionaryFilter filter;
  final String query;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onCollect;
  final void Function(Offset position, DictionaryRow row) onMenu;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    // What the list is actually ordered by, said plainly: the three paths
    // sort on three different keys and a wrong label is worse than none.
    final order = datasetOnly || filter == DictionaryFilter.untranslated
        ? l10n.dictOrderUsage
        : filter == DictionaryFilter.all && query.trim().isNotEmpty
        ? l10n.dictOrderRelevance
        : l10n.dictOrderAlpha;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Text(
                order,
                style: TextStyle(
                  fontSize: AppText.micro,
                  color: semantic.muted,
                ),
              ),
              const Spacer(),
              Text(
                l10n.dictResultCount(rows.length),
                style: TextStyle(
                  fontSize: AppText.micro,
                  color: semantic.muted,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _emptyMessage(l10n),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: AppText.secondary,
                        color: semantic.muted,
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  itemCount: rows.length,
                  itemBuilder: (context, index) => _DictRowTile(
                    row: rows[index],
                    selected:
                        tagLookupKey(rows[index].tag) ==
                        tagLookupKey(selected ?? ''),
                    onTap: () => onSelect(rows[index].tag),
                    onCollect: () => onCollect(rows[index].tag),
                    onContextMenu: (position) => onMenu(position, rows[index]),
                  ),
                ),
        ),
        Container(height: 1, color: semantic.line),
        const _CategoryLegend(),
      ],
    );
  }

  String _emptyMessage(AppLocalizations l10n) {
    if (query.trim().isNotEmpty) return l10n.dictNoResults;
    return switch (filter) {
      // With the dataset narrowing on, "nothing here" means this dataset has
      // no such tag — not that the glossary is empty.
      DictionaryFilter.all =>
        datasetOnly ? l10n.datasetTagsEmpty : l10n.dictGlossaryEmpty,
      DictionaryFilter.custom => l10n.dictCustomEmpty,
      DictionaryFilter.untranslated => l10n.dictUntranslatedEmpty,
    };
  }
}

class _DictRowTile extends StatelessWidget {
  const _DictRowTile({
    required this.row,
    required this.selected,
    required this.onTap,
    required this.onCollect,
    required this.onContextMenu,
  });

  final DictionaryRow row;
  final bool selected;
  final VoidCallback onTap;

  /// Takes an orphan row into the dictionary as a custom entry.
  final VoidCallback onCollect;

  /// Right-click: the row's deletions, without selecting it first.
  final ValueChanged<Offset> onContextMenu;

  /// The second line: the translation when there is one, and otherwise what
  /// the row is instead — untranslated, unknown, or both.
  String _subtitle(AppLocalizations l10n) {
    final gloss = row.translation?.text;
    if (gloss != null) {
      return row.orphan ? '$gloss · ${l10n.dictOrphanBadge}' : gloss;
    }
    if (row.orphan) return l10n.dictOrphanBadge;
    final category = row.category;
    return category == null
        ? l10n.dictUntranslated
        : '${l10n.dictUntranslated} · ${dictionaryCategoryLabel(l10n, category)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onSecondaryTapDown: (details) =>
              onContextMenu(details.globalPosition),
          onLongPressStart: (details) => onContextMenu(details.globalPosition),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.18)
                  : row.orphan
                  ? semantic.warn.withValues(alpha: 0.07)
                  : Colors.transparent,
              border: Border.all(
                color: selected
                    ? scheme.primary.withValues(alpha: 0.45)
                    : row.orphan
                    ? semantic.warn.withValues(alpha: 0.34)
                    : Colors.transparent,
              ),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Row(
              children: [
                // Category as a colour, not a word: the list is scanned, and a
                // dot costs no width in a 296px column.
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(right: 9),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: row.orphan
                        ? semantic.warn
                        : dictionaryCategoryColor(context, row.category),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        row.tag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: monoStyle(
                          context,
                          size: AppText.secondary,
                          color: selected ? scheme.onSurface : null,
                        ),
                      ),
                      Text(
                        _subtitle(l10n),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppText.micro,
                          color: semantic.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (row.orphan)
                  DictionaryMiniAction(
                    label: l10n.dictCollectAction,
                    color: semantic.warn,
                    onTap: onCollect,
                  )
                else if (row.custom)
                  DictionaryBadge(
                    label: l10n.dictCustomBadge,
                    color: scheme.primary,
                  )
                else if (row.postCount > 0)
                  Text(
                    _compactCount(row.postCount),
                    style: monoStyle(
                      context,
                      size: AppText.micro,
                      color: selected ? scheme.primary : semantic.muted,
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

/// What the dots in the list mean. A four-line key is cheaper than repeating
/// the category on every row, and the colours are otherwise unguessable.
class _CategoryLegend extends StatelessWidget {
  const _CategoryLegend();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Wrap(
        spacing: 10,
        runSpacing: 4,
        children: [
          for (final category in const [
            TagCategory.general,
            TagCategory.character,
            TagCategory.copyright,
            TagCategory.artist,
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dictionaryCategoryColor(context, category),
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  dictionaryCategoryLabel(l10n, category),
                  style: TextStyle(
                    fontSize: AppText.micro,
                    color: semantic.muted,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// `7.1M` rather than `7148213`: the list column is 40px wide and the exact
/// figure was never the point — only the order of magnitude is.
String _compactCount(int count) {
  if (count >= 1000000) {
    final m = count / 1000000;
    return '${m >= 10 ? m.toStringAsFixed(0) : m.toStringAsFixed(1)}M';
  }
  if (count >= 1000) {
    final k = count / 1000;
    return '${k >= 10 ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}K';
  }
  return '$count';
}
