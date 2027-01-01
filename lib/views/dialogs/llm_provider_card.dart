import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/llm_models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/panel_widgets.dart';
import 'llm_profile_fields.dart';

class LlmProviderCard extends StatefulWidget {
  const LlmProviderCard({
    super.key,
    required this.provider,
    required this.probing,
    required this.probeOk,
    required this.probeResult,
    required this.onProbe,
    required this.onChanged,
    required this.onDelete,
  });

  final LlmProvider provider;
  final bool probing;
  final bool probeOk;
  final String? probeResult;
  final VoidCallback onProbe;
  final void Function(
    String id, {
    String? name,
    String? baseUrl,
    String? apiKey,
    LlmApiKind? kind,
  })
  onChanged;
  final VoidCallback onDelete;

  @override
  State<LlmProviderCard> createState() => _ProviderCardState();
}

class _ProviderCardState extends State<LlmProviderCard> {
  late final TextEditingController _name;
  late final TextEditingController _baseUrl;
  late final TextEditingController _apiKey;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.provider.name);
    _baseUrl = TextEditingController(text: widget.provider.baseUrl);
    _apiKey = TextEditingController(text: widget.provider.apiKey);
    // A provider with no endpoint yet has nothing to summarise.
    _editing = widget.provider.baseUrl.trim().isEmpty;
  }

  @override
  void didUpdateWidget(LlmProviderCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.provider.id != widget.provider.id) {
      _name.text = widget.provider.name;
      _baseUrl.text = widget.provider.baseUrl;
      _apiKey.text = widget.provider.apiKey;
      _editing = widget.provider.baseUrl.trim().isEmpty;
    } else {
      // Presets replace the URL and a change of origin clears the secret.
      if (_baseUrl.text != widget.provider.baseUrl) {
        _baseUrl.text = widget.provider.baseUrl;
      }
      if (_apiKey.text != widget.provider.apiKey) {
        _apiKey.text = widget.provider.apiKey;
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _baseUrl.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  /// Keys are secrets even on screen: show just enough to tell two apart.
  String get _maskedKey {
    final key = widget.provider.apiKey;
    if (key.isEmpty) return '—';
    if (key.length <= 8) return '••••';
    return '${key.substring(0, 4)}••••${key.substring(key.length - 4)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 14),
      decoration: BoxDecoration(
        color: semantic.raised,
        border: Border.all(color: semantic.line),
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                l10n.llmProviderLabel,
                style: TextStyle(
                  fontSize: AppText.micro,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                  color: semantic.muted,
                ),
              ),
              const SizedBox(width: 10),
              if (widget.probeResult != null)
                Expanded(
                  child: Text(
                    widget.probeResult!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppText.small,
                      color: widget.probeOk ? semantic.ok : scheme.error,
                    ),
                  ),
                )
              else
                const Spacer(),
              TextButton(
                onPressed: widget.probing ? null : widget.onProbe,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(fontSize: AppText.secondary),
                ),
                child: Text(l10n.llmTestConnection),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _editing = !_editing;
                }),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(fontSize: AppText.secondary),
                ),
                child: Text(_editing ? l10n.save : l10n.llmEditProvider),
              ),
              PanelIconButton(
                icon: Icons.delete_outline,
                tooltip: l10n.delete,
                size: 15,
                color: scheme.error,
                onPressed: widget.onDelete,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!_editing)
            Wrap(
              spacing: 16,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  widget.provider.name,
                  style: const TextStyle(
                    fontSize: AppText.base,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                _Fact(label: llmKindLabel(widget.provider.kind), mono: false),
                _Fact(label: widget.provider.baseUrl),
                _Fact(label: _maskedKey),
              ],
            )
          else ...[
            LlmTextField(
              label: l10n.llmProfileName,
              controller: _name,
              onChanged: (value) =>
                  widget.onChanged(widget.provider.id, name: value.trim()),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    l10n.llmPreset,
                    style: TextStyle(
                      fontSize: AppText.secondary,
                      color: semantic.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final entry in LlmProviderProfile.presets.entries)
                        _PresetChip(
                          label: entry.key,
                          onTap: () => widget.onChanged(
                            widget.provider.id,
                            kind: entry.value.$1,
                            baseUrl: entry.value.$2,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LlmTextField(
              label: l10n.llmBaseUrl,
              controller: _baseUrl,
              mono: true,
              onChanged: (value) =>
                  widget.onChanged(widget.provider.id, baseUrl: value.trim()),
            ),
            const SizedBox(height: 10),
            LlmTextField(
              label: l10n.llmApiKey,
              controller: _apiKey,
              mono: true,
              obscure: true,
              onChanged: (value) =>
                  widget.onChanged(widget.provider.id, apiKey: value.trim()),
            ),
            const SizedBox(height: 5),
            Text(
              l10n.llmApiKeyPlaintextNote,
              style: TextStyle(fontSize: AppText.small, color: semantic.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, this.mono = true});

  final String label;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Text(
      label.isEmpty ? '—' : label,
      style: mono
          ? monoStyle(context, size: AppText.small, color: semantic.muted)
          : TextStyle(fontSize: AppText.small, color: semantic.muted),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            border: Border.all(color: semantic.line),
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Text(
            label,
            style: TextStyle(fontSize: AppText.small, color: semantic.muted),
          ),
        ),
      ),
    );
  }
}
