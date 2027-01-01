import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../theme/app_theme.dart';

/// How many missing-tag chips the collect banner draws before it stops and
/// says how many are left. A dataset can arrive with hundreds of unknown tags
/// and the banner is a prompt, not a list view.
const _missingChipLimit = 18;

/// The banner over the list: tags this dataset uses that the dictionary has
/// never heard of. Every one of them renders untranslated everywhere and is
/// missing from the completion list, which is a state worth naming.
class MissingTagsBanner extends StatelessWidget {
  const MissingTagsBanner({
    super.key,
    required this.missing,
    required this.onIgnore,
    required this.onCollectAll,
    required this.onCollect,
  });

  final List<({String tag, int count})> missing;
  final VoidCallback onIgnore;
  final VoidCallback onCollectAll;
  final ValueChanged<String> onCollect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final shown = missing.take(_missingChipLimit).toList();
    final rest = missing.length - shown.length;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
      decoration: BoxDecoration(
        color: semantic.warn.withValues(alpha: 0.06),
        border: Border(bottom: BorderSide(color: semantic.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // One tight Expanded holding every piece of text, so the two
              // actions keep the right edge: a Spacer among several flex
              // children only ever gets its own share of the slack, and the
              // rest lands after the buttons.
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_outlined,
                      size: 14,
                      color: semantic.warn,
                    ),
                    const SizedBox(width: 7),
                    // Both texts shrink; neither may push the actions off the
                    // end, because the whole banner exists to offer them.
                    Flexible(
                      child: Text(
                        l10n.dictMissingTitle(missing.length),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: AppText.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        l10n.dictMissingDesc,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppText.micro,
                          color: semantic.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onIgnore,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: semantic.muted,
                ),
                child: Text(
                  l10n.dictMissingIgnore,
                  style: const TextStyle(fontSize: AppText.secondary),
                ),
              ),
              OutlinedButton(
                onPressed: onCollectAll,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  l10n.dictMissingCollectAll,
                  style: const TextStyle(fontSize: AppText.secondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final entry in shown)
                _MissingChip(
                  tag: entry.tag,
                  count: entry.count,
                  onTap: () => onCollect(entry.tag),
                ),
              if (rest > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    l10n.dictMissingMore(rest),
                    style: TextStyle(
                      fontSize: AppText.micro,
                      color: semantic.muted,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MissingChip extends StatelessWidget {
  const _MissingChip({
    required this.tag,
    required this.count,
    required this.onTap,
  });

  final String tag;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: l10n.dictCollectAction,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: semantic.raised,
              border: Border.all(color: semantic.line),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(tag, style: monoStyle(context, size: AppText.secondary)),
                const SizedBox(width: 7),
                Text(
                  l10n.dictMissingUsage(count),
                  style: TextStyle(
                    fontSize: AppText.micro,
                    color: semantic.muted,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.add, size: 12, color: scheme.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
