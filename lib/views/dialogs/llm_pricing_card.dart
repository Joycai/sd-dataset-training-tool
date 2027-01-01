import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/llm_models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/panel_widgets.dart';

class LlmPricingCard extends StatelessWidget {
  const LlmPricingCard({
    super.key,
    required this.pricing,
    required this.onChanged,
  });

  final LlmPricing? pricing;
  final ValueChanged<LlmPricing?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final enabled = pricing != null;
    final value = pricing ?? const LlmPricing();

    return Container(
      padding: EdgeInsets.fromLTRB(14, 8, 14, enabled ? 12 : 8),
      decoration: BoxDecoration(
        border: Border.all(color: semantic.line),
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.llmPricingTitle,
                  style: const TextStyle(
                    fontSize: AppText.secondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AppSwitch(
                value: enabled,
                onChanged: (on) => onChanged(on ? const LlmPricing() : null),
              ),
            ],
          ),
          if (enabled) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _PriceField(
                    label: l10n.llmPriceInput,
                    value: value.input,
                    onChanged: (v) => onChanged(value.copyWith(input: v)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PriceField(
                    label: l10n.llmPriceOutput,
                    value: value.output,
                    onChanged: (v) => onChanged(value.copyWith(output: v)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PriceField(
                    label: l10n.llmPriceCacheRead,
                    value: value.cacheRead,
                    onChanged: (v) => onChanged(value.copyWith(cacheRead: v)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _PriceField(
                    label: l10n.llmPriceCacheWrite,
                    value: value.cacheWrite,
                    onChanged: (v) => onChanged(value.copyWith(cacheWrite: v)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              l10n.llmPricingNote,
              style: TextStyle(fontSize: AppText.small, color: semantic.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _PriceField extends StatefulWidget {
  const _PriceField({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_PriceField> createState() => _PriceFieldState();
}

class _PriceFieldState extends State<_PriceField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value == 0 ? '' : widget.value.toStringAsFixed(2),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: AppText.micro, color: semantic.muted),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: _controller,
          keyboardType: TextInputType.number,
          style: monoStyle(context, size: AppText.secondary),
          decoration: const InputDecoration(prefixText: r'$ '),
          onChanged: (text) =>
              widget.onChanged(double.tryParse(text.trim()) ?? 0),
        ),
      ],
    );
  }
}
