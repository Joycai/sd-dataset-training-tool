import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/tag_dictionary.dart';
import '../../../theme/app_theme.dart';

class DictionaryBadge extends StatelessWidget {
  const DictionaryBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(AppRadii.pill),
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: AppText.micro, color: color),
    ),
  );
}

/// A hairline text button sized for a header row — smaller than an
/// [OutlinedButton] and quiet enough to sit beside a title.
class DictionaryMiniAction extends StatelessWidget {
  const DictionaryMiniAction({
    super.key,
    required this.label,
    this.icon,
    this.color,
    this.accent = false,
    this.busy = false,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final bool accent;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final tint = color ?? (accent ? scheme.primary : semantic.muted);
    return MouseRegion(
      cursor: onTap == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            border: Border.all(
              color: accent ? tint.withValues(alpha: 0.5) : semantic.line,
            ),
            borderRadius: BorderRadius.circular(AppRadii.input),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                SizedBox(
                  width: 11,
                  height: 11,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: tint,
                  ),
                )
              else if (icon != null)
                Icon(icon, size: 12, color: tint),
              if (busy || icon != null) const SizedBox(width: 5),
              // Flexible even though the row is min-sized: these sit in wraps
              // that hand down a bounded width, and a localized label longer
              // than its slot must ellipsize rather than overflow.
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppText.micro, color: tint),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget dictionaryFieldLabel(String text, AppSemanticColors semantic) => Padding(
  padding: const EdgeInsets.only(bottom: 5),
  child: Text(
    text,
    style: TextStyle(
      fontSize: AppText.micro,
      color: semantic.muted,
      fontWeight: FontWeight.w600,
    ),
  ),
);

/// Danbooru's own category hues, which is what makes them worth using: a user
/// who has ever browsed danbooru already reads blue as general and green as a
/// character. Fixed rather than derived from the accent — they are data, and
/// the accent means selection.
Color dictionaryCategoryColor(BuildContext context, TagCategory? category) =>
    switch (category) {
      TagCategory.general => const Color(0xFF7FA7D9),
      TagCategory.character => const Color(0xFF8FCB9B),
      TagCategory.copyright => const Color(0xFFB79AD6),
      TagCategory.artist => const Color(0xFFD98E8E),
      TagCategory.meta => const Color(0xFFD9B384),
      null => context.semantic.muted,
    };

String dictionaryCategoryLabel(AppLocalizations l10n, TagCategory category) =>
    switch (category) {
      TagCategory.general => l10n.dictCategoryGeneral,
      TagCategory.artist => l10n.dictCategoryArtist,
      TagCategory.copyright => l10n.dictCategoryCopyright,
      TagCategory.character => l10n.dictCategoryCharacter,
      TagCategory.meta => l10n.dictCategoryMeta,
    };
