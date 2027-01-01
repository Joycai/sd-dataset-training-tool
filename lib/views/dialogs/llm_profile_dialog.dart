import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/llm_models.dart';
import '../../services/llm/llm_client.dart';
import '../../state/app_state.dart';
import '../../state/llm_profile_editor.dart';
import '../../theme/app_theme.dart';
import '../../widgets/panel_widgets.dart';
import 'llm_model_form.dart';
import 'llm_probe_dialog.dart';
import 'llm_provider_card.dart';
import 'llm_provider_tree.dart';

/// Management dialog for LLM backends, as a provider → model tree.
///
/// The endpoint and its credentials belong to the provider and are entered
/// once; each model under it carries only what actually differs per model.
/// That is the whole point of the two levels — adding a second model from
/// the same vendor used to mean re-typing the URL and the key.
Future<void> showLlmProfilesDialog(BuildContext context) => showDialog(
  context: context,
  builder: (_) => ChangeNotifierProvider.value(
    value: context.read<AppState>(),
    child: const _LlmProvidersDialog(),
  ),
);

class _LlmProvidersDialog extends StatefulWidget {
  const _LlmProvidersDialog();

  @override
  State<_LlmProvidersDialog> createState() => _LlmProvidersDialogState();
}

class _LlmProvidersDialogState extends State<_LlmProvidersDialog> {
  late final LlmProfileEditor _editor;
  final Set<String> _collapsed = {};

  int _probeGeneration = 0;
  bool _probing = false;
  bool _probeOk = false;
  LlmProvider? _resultProvider;
  String? _probeResult;

  @override
  void initState() {
    super.initState();
    _editor = LlmProfileEditor(context.read<AppState>());
  }

  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  void _select(String? providerId, [String? modelId]) {
    setState(() {
      _editor.select(providerId, modelId);
      _probeGeneration++;
      _probing = false;
      _probeResult = null;
    });
  }

  Future<void> _addProvider() async {
    final id = await _editor.addProvider(
      AppLocalizations.of(context)!.llmNewProfileName,
    );
    if (mounted) _select(id);
  }

  Future<void> _addModel(LlmProvider provider) async {
    final id = await _editor.addModel(provider.id);
    if (mounted) _select(provider.id, id);
  }

  Future<void> _deleteProvider(LlmProvider provider) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.llmDeleteConfirmTitle),
        content: Text(l10n.llmDeleteConfirmContent(provider.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _editor.deleteProvider(provider.id);
    if (mounted) _select(null);
  }

  Future<void> _deleteModel(LlmProvider provider, LlmModelConfig model) async {
    await _editor.deleteModel(provider.id, model.id);
    if (mounted) _select(provider.id);
  }

  Future<void> _probe(LlmProvider provider) async {
    final generation = ++_probeGeneration;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _probing = true;
      _probeResult = null;
    });
    final watch = Stopwatch()..start();
    final error = await _editor.probe(provider);
    watch.stop();
    if (!mounted || generation != _probeGeneration) return;
    setState(() {
      _probing = false;
      // Editing a provider replaces its immutable snapshot even if its
      // local id stays the same. A reply for the old endpoint is stale.
      if (!identical(provider, _editor.provider)) return;
      _resultProvider = provider;
      _probeOk = error == null;
      _probeResult = error == null
          ? l10n.llmTestOk(watch.elapsedMilliseconds)
          : l10n.llmTestFailed(error);
    });
  }

  /// Detects what the endpoint actually accepts and, if the user applies the
  /// result, writes it onto the model.
  Future<void> _detect(LlmProvider provider, LlmModelConfig model) async {
    setState(() => _probeResult = null);
    final updated = await showLlmProbeDialog(
      context,
      provider: provider,
      model: model,
      inspector: _editor.inspectorFor(provider.resolve(model).kind),
    );
    if (updated == null || !mounted) return;
    await _editor.applyMeasurement(provider.resolve(model), updated);
  }

  Future<void> _fetchModels() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _probeResult = null);
    try {
      await _editor.chooseModel((names) async {
        if (!mounted) return null;
        if (names.isEmpty) {
          setState(() {
            _resultProvider = _editor.provider;
            _probeOk = false;
            _probeResult = l10n.llmNoModelsFound;
          });
          return null;
        }
        return showDialog<String>(
          context: context,
          builder: (_) => _ModelNamePicker(names: names),
        );
      });
    } on LlmException catch (e) {
      if (!mounted) return;
      setState(() {
        _probeOk = false;
        _resultProvider = _editor.provider;
        _probeResult = l10n.llmTestFailed(e.message);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    // watch, not read: saving rebuilds the tree and the form underneath.
    final providers = context.watch<AppState>().llmProviders;
    final provider = _editor.provider;
    final model = _editor.model;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880, maxHeight: 620),
        child: GlassSurface(
          borderRadius: BorderRadius.circular(14),
          blurSigma: 14,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(18, 12, 10, 12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: semantic.line)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.llmProfilesTitle,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    PanelIconButton(
                      icon: Icons.close,
                      tooltip: l10n.cancel,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 236,
                      child: LlmProviderTree(
                        providers: providers,
                        selectedProviderId: _editor.providerId,
                        selectedModelId: _editor.modelId,
                        collapsed: _collapsed,
                        onToggleCollapse: (id) => setState(() {
                          if (!_collapsed.remove(id)) _collapsed.add(id);
                        }),
                        onSelectProvider: _select,
                        onSelectModel: _select,
                        onAddModel: _addModel,
                        onAddProvider: _addProvider,
                      ),
                    ),
                    Container(width: 1, color: semantic.line),
                    Expanded(
                      child: provider == null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  l10n.llmSelectProfileHint,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: AppText.secondary,
                                    color: semantic.muted,
                                  ),
                                ),
                              ),
                            )
                          : SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                16,
                                20,
                                20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  LlmProviderCard(
                                    provider: provider,
                                    probing: _probing,
                                    probeOk: _probeOk,
                                    probeResult:
                                        identical(provider, _resultProvider)
                                        ? _probeResult
                                        : null,
                                    onProbe: () => _probe(provider),
                                    onChanged: _editor.editEndpoint,
                                    onDelete: () => _deleteProvider(provider),
                                  ),
                                  const SizedBox(height: 16),
                                  if (model != null)
                                    LlmModelForm(
                                      // Rebuild the form's controllers when
                                      // the selection moves to another model.
                                      key: ValueKey((provider.id, model.id)),
                                      provider: provider,
                                      model: model,
                                      onFetchModels: _fetchModels,
                                      onDetect: () => _detect(provider, model),
                                      onChanged: (edit) => _editor.editModel(
                                        provider.id,
                                        model.id,
                                        edit,
                                      ),
                                      onDelete: () =>
                                          _deleteModel(provider, model),
                                    ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Filterable list of the model names the server reported.
class _ModelNamePicker extends StatefulWidget {
  const _ModelNamePicker({required this.names});

  final List<String> names;

  @override
  State<_ModelNamePicker> createState() => _ModelNamePickerState();
}

class _ModelNamePickerState extends State<_ModelNamePicker> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final query = _filter.trim().toLowerCase();
    final visible = query.isEmpty
        ? widget.names
        : widget.names.where((n) => n.toLowerCase().contains(query)).toList();

    return AlertDialog(
      title: Text(l10n.llmModel),
      content: SizedBox(
        width: 420,
        height: 380,
        child: Column(
          children: [
            PanelSearchField(
              hint: l10n.aiModelFilterHint,
              padding: EdgeInsets.zero,
              onChanged: (value) => setState(() => _filter = value),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: visible.length,
                itemBuilder: (context, index) => ListTile(
                  dense: true,
                  title: Text(
                    visible[index],
                    style: monoStyle(context, size: AppText.secondary),
                  ),
                  onTap: () => Navigator.of(context).pop(visible[index]),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}
