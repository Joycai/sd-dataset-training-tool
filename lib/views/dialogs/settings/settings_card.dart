import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';

class SettingsCard extends StatelessWidget {
  const SettingsCard({
    super.key,
    this.title,
    required this.children,
    this.danger = false,
  });

  /// Null when the sidebar entry already names this group — a card headed
  /// "Appearance" under a sidebar row reading "Appearance" is just an echo.
  final String? title;
  final List<Widget> children;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final borderColor = danger
        ? Color.alphaBlend(scheme.error.withAlpha(115), semantic.line)
        : semantic.line;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: semantic.raised,
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: semantic.line)),
              ),
              child: Text(
                title!,
                style: TextStyle(
                  fontSize: AppText.secondary,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: danger ? scheme.error : semantic.muted,
                ),
              ),
            ),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(),
            children[i],
          ],
        ],
      ),
    );
  }
}

class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    required this.description,
    required this.control,
  });

  final String title;
  final String description;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(fontSize: 12, color: semantic.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          control,
        ],
      ),
    );
  }
}
