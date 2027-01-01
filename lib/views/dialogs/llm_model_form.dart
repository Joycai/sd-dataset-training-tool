import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/llm_models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/panel_widgets.dart';
import 'llm_pricing_card.dart';
import 'llm_profile_fields.dart';

/// Context window stops. The slider is evenly spaced across them rather than
/// linear in tokens: 8K and 16K would otherwise share the first percent of
/// the track while 1M swallowed the rest.
const List<int> _contextStops = [
  8192,
  16384,
  32768,
  65536,
  131072,
  200000,
  1000000,
];

String _formatTokens(int tokens) {
  if (tokens >= 1000000) return '${(tokens / 1048576).round()}M';
  return '${(tokens / 1024).round()}K';
}

// Apply each field change to the latest persisted model, even when several
// platform input events arrive before Flutter rebuilds the form.
typedef LlmModelEdit = LlmModelConfig Function(LlmModelConfig current);

class LlmModelForm extends StatefulWidget {
  const LlmModelForm({
    super.key,
    required this.provider,
    required this.model,
    required this.onChanged,
    required this.onFetchModels,
    required this.onDetect,
    required this.onDelete,
  });

  final LlmProvider provider;
  final LlmModelConfig model;
  final ValueChanged<LlmModelEdit> onChanged;
  final VoidCallback onFetchModels;
  final VoidCallback onDetect;
  final VoidCallback onDelete;

  @override
  State<LlmModelForm> createState() => _ModelFormState();
}

class _ModelFormState extends State<LlmModelForm> {
  late final TextEditingController _modelId;
  late final TextEditingController _displayName;
  late final TextEditingController _maxOutput;

  @override
  void initState() {
    super.initState();
    _modelId = TextEditingController(text: widget.model.modelId);
    _displayName = TextEditingController(text: widget.model.displayName);
    _maxOutput = TextEditingController(text: '${widget.model.maxOutputTokens}');
  }

  @override
  void didUpdateWidget(LlmModelForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The fetch-from-server picker writes the id from outside the form.
    if (_modelId.text != widget.model.modelId) {
      _modelId.text = widget.model.modelId;
    }
    // Applying a probe can change the budget. Clearing a stale measurement
    // while typing a model ID must not recreate the form and lose focus.
    if (oldWidget.model.maxOutputTokens != widget.model.maxOutputTokens &&
        _maxOutput.text != '${widget.model.maxOutputTokens}') {
      _maxOutput.text = '${widget.model.maxOutputTokens}';
    }
  }

  @override
  void dispose() {
    _modelId.dispose();
    _displayName.dispose();
    _maxOutput.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final model = widget.model;
    // Snap to the nearest stop so a value from an older build still lands on
    // the track instead of between two notches.
    var stopIndex = 0;
    for (var i = 0; i < _contextStops.length; i++) {
      if (_contextStops[i] <= model.contextWindow) stopIndex = i;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: LlmTextField(
                label: l10n.llmModel,
                controller: _modelId,
                mono: true,
                onChanged: (value) => widget.onChanged(
                  (current) => current.copyWith(
                    modelId: value.trim(),
                    effort: LlmEffort.defaultValue,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: widget.onFetchModels,
              icon: const Icon(Icons.download, size: 14),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(fontSize: AppText.secondary),
              ),
              label: Text(l10n.llmFetchModels),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LlmTextField(
          label: l10n.llmDisplayName,
          controller: _displayName,
          onChanged: (value) => widget.onChanged(
            (current) => current.copyWith(displayName: value),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Text(
              l10n.llmContextWindow,
              style: TextStyle(
                fontSize: AppText.secondary,
                color: semantic.muted,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: widget.onDetect,
              icon: const Icon(Icons.speed, size: 14),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(fontSize: AppText.secondary),
              ),
              label: Text(l10n.llmDetect),
            ),
            const SizedBox(width: 8),
            Text(
              _formatTokens(model.contextWindow),
              style: monoStyle(
                context,
                size: AppText.secondary,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
        Slider(
          value: stopIndex.toDouble(),
          max: (_contextStops.length - 1).toDouble(),
          divisions: _contextStops.length - 1,
          label: _formatTokens(_contextStops[stopIndex]),
          onChanged: (value) => widget.onChanged(
            (current) =>
                current.copyWith(contextWindow: _contextStops[value.round()]),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final stop in _contextStops)
              Text(
                _formatTokens(stop),
                style: monoStyle(
                  context,
                  size: AppText.micro,
                  color: semantic.muted,
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LlmTextField(
                label: l10n.llmMaxOutput,
                controller: _maxOutput,
                mono: true,
                keyboardType: TextInputType.number,
                onChanged: (value) {
                  final parsed = int.tryParse(value.trim());
                  if (parsed != null && parsed > 0) {
                    widget.onChanged(
                      (current) => current.copyWith(maxOutputTokens: parsed),
                    );
                  }
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _ReasoningSettings(
                model: model,
                kind: model.protocol ?? widget.provider.kind,
                onChanged: widget.onChanged,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _LabeledDropdown<LlmApiKind>(
          key: ValueKey(
            '${model.id}-${model.protocol?.id}-${widget.provider.kind.id}',
          ),
          initialValue: model.protocol ?? widget.provider.kind,
          label: l10n.llmProtocol,
          items: [
            for (final kind in LlmApiKind.values)
              DropdownMenuItem(value: kind, child: Text(llmKindLabel(kind))),
          ],
          onChanged: (value) {
            if (value != null) {
              widget.onChanged(
                (current) => current.copyWith(
                  protocol: value,
                  effort: LlmEffort.defaultValue,
                  reasoningDialect: LlmReasoningDialect.automatic,
                ),
              );
            }
          },
        ),
        const SizedBox(height: 12),
        if (model.hasMeasurement) _MeasurementNote(model: model),
        _InlineSwitchRow(
          label: l10n.llmSupportsVision,
          description: l10n.llmSupportsVisionDesc,
          value: model.supportsVision,
          onChanged: (value) => widget.onChanged(
            (current) => current.copyWith(supportsVision: value),
          ),
        ),
        const SizedBox(height: 6),
        LlmPricingCard(
          pricing: model.pricing,
          onChanged: (pricing) => widget.onChanged(
            (current) => pricing == null
                ? current.copyWith(clearPricing: true)
                : current.copyWith(pricing: pricing),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.llmInheritsFromProvider(widget.provider.name),
                style: TextStyle(
                  fontSize: AppText.small,
                  color: semantic.muted,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: widget.onDelete,
              icon: const Icon(Icons.delete_outline, size: 15),
              style: TextButton.styleFrom(
                foregroundColor: scheme.error,
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(fontSize: AppText.secondary),
              ),
              label: Text(l10n.llmDeleteModel),
            ),
          ],
        ),
      ],
    );
  }
}

/// What the last detection run found, and when.
///
/// The timestamp is not decoration: the same model name behind a relay can
/// route to a different upstream tomorrow, so a measurement is a reading from
/// one moment rather than a property of the model.
class _MeasurementNote extends StatelessWidget {
  const _MeasurementNote({required this.model});

  final LlmModelConfig model;

  /// `2026-08-02T14:31:07.123` → `2026-08-02 14:31`.
  static String _formatStamp(String iso) {
    if (iso.length < 16) return iso;
    return iso.substring(0, 16).replaceFirst('T', ' ');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LlmBadge(text: l10n.llmMeasuredBadge),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.llmMeasuredSummary(
                    _formatStamp(model.measuredAt),
                    model.measuredContextWindow > 0
                        ? _formatTokens(model.measuredContextWindow)
                        : '—',
                    model.measuredMaxOutput > 0
                        ? '${model.measuredMaxOutput}'
                        : '—',
                  ),
                  style: TextStyle(
                    fontSize: AppText.small,
                    color: semantic.muted,
                  ),
                ),
              ),
            ],
          ),
          if (model.silentTruncation)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.llmMeasuredTruncationWarning,
                style: TextStyle(fontSize: AppText.small, color: scheme.error),
              ),
            ),
        ],
      ),
    );
  }
}

class _InlineSwitchRow extends StatelessWidget {
  const _InlineSwitchRow({
    required this.label,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: AppText.base)),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: AppText.small,
                    color: semantic.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          AppSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// Matches the styling of the adjacent text fields.
class _LabeledDropdown<T> extends StatelessWidget {
  const _LabeledDropdown({
    super.key,
    required this.label,
    required this.initialValue,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T initialValue;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semantic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: AppText.secondary, color: semantic.muted),
        ),
        const SizedBox(height: 5),
        Semantics(
          label: label,
          child: DropdownButtonFormField<T>(
            initialValue: initialValue,
            isExpanded: true,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: AppText.base,
              color: theme.colorScheme.onSurface,
            ),
            icon: const Icon(Icons.expand_more, size: 16),
            iconEnabledColor: semantic.muted,
            dropdownColor: semantic.raised,
            borderRadius: BorderRadius.circular(AppRadii.control),
            items: items,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _ReasoningSettings extends StatelessWidget {
  const _ReasoningSettings({
    required this.model,
    required this.kind,
    required this.onChanged,
  });
  final LlmModelConfig model;
  final LlmApiKind kind;
  final ValueChanged<LlmModelEdit> onChanged;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final dialect = resolveReasoningDialect(
      model.reasoningDialect,
      model.modelId,
      anthropic: kind == LlmApiKind.anthropic,
    );
    final efforts = kind == LlmApiKind.gemini
        ? [
            LlmEffort.defaultValue,
            LlmEffort.low,
            LlmEffort.medium,
            LlmEffort.high,
          ]
        : availableEfforts(dialect, model.modelId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _LabeledDropdown<LlmEffort>(
          key: ValueKey('${model.id}-${model.effort}-${efforts.join()}'),
          initialValue: efforts.contains(model.effort)
              ? model.effort
              : LlmEffort.defaultValue,
          label: l10n.llmEffort,
          items: [
            for (final effort in efforts)
              DropdownMenuItem(
                value: effort,
                child: Text(
                  effort == LlmEffort.defaultValue
                      ? l10n.llmEffortDefault
                      : effort == LlmEffort.off
                      ? l10n.llmEffortOff
                      : effort.name,
                ),
              ),
          ],
          onChanged: (value) {
            if (value != null) {
              onChanged((current) => current.copyWith(effort: value));
            }
          },
        ),
        if (kind == LlmApiKind.openaiCompat ||
            kind == LlmApiKind.anthropic) ...[
          const SizedBox(height: 8),
          _LabeledDropdown<LlmReasoningDialect>(
            key: ValueKey('${model.id}-${model.reasoningDialect}-$kind'),
            initialValue: model.reasoningDialect,
            label: l10n.llmReasoningDialect,
            items: [
              for (final d in LlmReasoningDialect.values.where(
                (d) =>
                    kind != LlmApiKind.anthropic ||
                    d == LlmReasoningDialect.automatic ||
                    d == LlmReasoningDialect.adaptive ||
                    d == LlmReasoningDialect.disabled ||
                    d == model.reasoningDialect,
              ))
                DropdownMenuItem(
                  value: d,
                  child: Text(switch (d) {
                    LlmReasoningDialect.automatic => l10n.llmEffortDefault,
                    LlmReasoningDialect.standard => 'reasoning_effort',
                    LlmReasoningDialect.deepseek => 'DeepSeek',
                    LlmReasoningDialect.qwen => 'Qwen 3.8',
                    LlmReasoningDialect.adaptive => 'Adaptive (Claude)',
                    LlmReasoningDialect.disabled => l10n.llmReasoningDisabled,
                  }),
                ),
            ],
            onChanged: (value) {
              if (value != null) {
                onChanged(
                  (current) => current.copyWith(
                    reasoningDialect: value,
                    effort: LlmEffort.defaultValue,
                  ),
                );
              }
            },
          ),
        ],
      ],
    );
  }
}
