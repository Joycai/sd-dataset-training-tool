import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/llm_models.dart';
import '../../theme/app_theme.dart';
import 'llm_profile_fields.dart';

class LlmProviderTree extends StatelessWidget {
  const LlmProviderTree({
    super.key,
    required this.providers,
    required this.selectedProviderId,
    required this.selectedModelId,
    required this.collapsed,
    required this.onToggleCollapse,
    required this.onSelectProvider,
    required this.onSelectModel,
    required this.onAddModel,
    required this.onAddProvider,
  });

  final List<LlmProvider> providers;
  final String? selectedProviderId;
  final String? selectedModelId;
  final Set<String> collapsed;
  final ValueChanged<String> onToggleCollapse;
  final ValueChanged<String> onSelectProvider;
  final void Function(String providerId, String modelId) onSelectModel;
  final ValueChanged<LlmProvider> onAddModel;
  final VoidCallback onAddProvider;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
            children: [
              for (final provider in providers) ...[
                _TreeRow(
                  label: provider.name,
                  detail:
                      '${llmKindLabel(provider.kind)} · '
                      '${provider.models.length}',
                  selected:
                      provider.id == selectedProviderId &&
                      selectedModelId == null,
                  leading: _DisclosureArrow(
                    expanded: !collapsed.contains(provider.id),
                    onTap: () => onToggleCollapse(provider.id),
                  ),
                  trailing: _EndpointDot(provider: provider),
                  onTap: () => onSelectProvider(provider.id),
                ),
                if (!collapsed.contains(provider.id)) ...[
                  for (final model in provider.models)
                    _TreeRow(
                      indent: 22,
                      label: model.label,
                      mono: true,
                      badge: model.supportsVision ? l10n.llmVisionBadge : null,
                      selected:
                          provider.id == selectedProviderId &&
                          model.id == selectedModelId,
                      onTap: () => onSelectModel(provider.id, model.id),
                    ),
                  _TreeRow(
                    indent: 22,
                    label: l10n.llmAddModel,
                    muted: true,
                    selected: false,
                    onTap: () => onAddModel(provider),
                  ),
                ],
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          child: _DashedAddButton(
            label: l10n.llmAddProvider,
            onTap: onAddProvider,
            color: semantic.muted,
            lineColor: semantic.line,
          ),
        ),
      ],
    );
  }
}

class _TreeRow extends StatelessWidget {
  const _TreeRow({
    required this.label,
    required this.selected,
    required this.onTap,
    this.detail,
    this.badge,
    this.leading,
    this.trailing,
    this.indent = 0,
    this.mono = false,
    this.muted = false,
  });

  final String label;
  final String? detail;
  final String? badge;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;
  final Widget? trailing;
  final double indent;
  final bool mono;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = context.semantic;
    final color = muted
        ? semantic.muted
        : selected
        ? scheme.onSurface
        : semantic.muted;

    return Padding(
      padding: EdgeInsets.fromLTRB(indent, 1, 0, 1),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.20)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadii.input),
            ),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 4)],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: mono
                        ? monoStyle(context, size: AppText.small, color: color)
                        : TextStyle(
                            fontSize: AppText.secondary,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: color,
                          ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 6),
                  LlmBadge(text: badge!),
                ],
                if (detail != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      detail!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppText.micro,
                        color: semantic.muted,
                      ),
                    ),
                  ),
                ],
                if (trailing != null) ...[const SizedBox(width: 6), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DisclosureArrow extends StatelessWidget {
  const _DisclosureArrow({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Icon(
        expanded ? Icons.expand_more : Icons.chevron_right,
        size: 15,
        color: context.semantic.muted,
      ),
    );
  }
}

/// Whether the provider looks usable at a glance — it needs an endpoint.
class _EndpointDot extends StatelessWidget {
  const _EndpointDot({required this.provider});

  final LlmProvider provider;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final configured = provider.baseUrl.trim().isNotEmpty;
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: configured ? semantic.ok : semantic.muted,
      ),
    );
  }
}

class _DashedAddButton extends StatelessWidget {
  const _DashedAddButton({
    required this.label,
    required this.onTap,
    required this.color,
    required this.lineColor,
  });

  final String label;
  final VoidCallback onTap;
  final Color color;
  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(
            border: Border.all(color: lineColor),
            borderRadius: BorderRadius.circular(AppRadii.input),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, size: 14, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(fontSize: AppText.secondary, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
