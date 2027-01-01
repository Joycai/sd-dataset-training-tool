import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'library_controls.dart';

/// Unknown tags on the current image, narrowed by the same query as the groups.
class NewLibraryTags extends StatelessWidget {
  const NewLibraryTags({super.key, required this.newTags});
  final List<String> newTags;

  @override
  Widget build(BuildContext context) {
    final appState = context.read<AppState>();
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        // A hairline, not a card: this is a section of the
        // same list, not a separate surface.
        Container(height: 1, color: semantic.line),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      l10n.newTagsSection,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppText.secondary,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${newTags.length}',
                    style: monoStyle(
                      context,
                      size: AppText.small,
                      color: semantic.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            LibraryLinkButton(
              label: l10n.addAllToLibrary,
              onTap: () => appState.addCommonTags(newTags),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final tag in newTags)
              _NewTagChip(
                label: tag,
                onTap: () => appState.addCommonTags([tag]),
              ),
          ],
        ),
      ],
    );
  }
}

class _NewTagChip extends StatelessWidget {
  const _NewTagChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: CustomPaint(
          painter: _DashedPillBorder(color: semantic.warn.withAlpha(140)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add, size: 10, color: semantic.warn),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: AppText.small,
                    color: semantic.warn,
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

/// Dashed pill outline for the "not in the library yet" chips — a proposal
/// reads as provisional, which a solid border does not convey.
class _DashedPillBorder extends CustomPainter {
  const _DashedPillBorder({required this.color});

  final Color color;

  static const double _dash = 3.5;
  static const double _gap = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + _dash), paint);
        distance += _dash + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPillBorder oldDelegate) =>
      oldDelegate.color != color;
}
