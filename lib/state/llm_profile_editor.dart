import '../models/llm_models.dart';
import '../services/llm/llm_client.dart';
import '../services/llm/llm_client_factory.dart';
import 'app_state.dart';

/// Dialog-scoped selection and requests. AppState remains the only owner of
/// persisted profiles. Always look them up again after an asynchronous step.
class LlmProfileEditor {
  LlmProfileEditor(this._app);

  final AppState _app;
  final _clients = {
    for (final kind in LlmApiKind.values) kind: createLlmClient(kind),
  };
  int _idCounter = 0;
  int _request = 0;
  String? _providerId;
  String? _modelId;

  String? get providerId => _providerId;
  String? get modelId => _modelId;
  LlmProvider? get provider =>
      _app.llmProviders.where((p) => p.id == _providerId).firstOrNull;
  LlmModelConfig? get model =>
      provider?.models.where((m) => m.id == _modelId).firstOrNull;

  void select(String? providerId, [String? modelId]) {
    if (providerId != _providerId || modelId != _modelId) _request++;
    _providerId = providerId;
    _modelId = modelId;
  }

  String _newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';

  Future<String> addProvider(String name) async {
    final added = LlmProvider(id: _newId('provider'), name: name);
    await _app.updateLlmProviders([..._app.llmProviders, added]);
    return added.id;
  }

  Future<void> deleteProvider(String id) => _app.updateLlmProviders([
    for (final p in _app.llmProviders)
      if (p.id != id) p,
  ]);

  Future<String> addModel(String providerId) async {
    final added = LlmModelConfig(id: _newId('model'), modelId: '');
    await _update(providerId, (p) => p.copyWith(models: [...p.models, added]));
    return added.id;
  }

  Future<void> deleteModel(String providerId, String id) => _update(
    providerId,
    (p) => p.copyWith(
      models: [
        for (final m in p.models)
          if (m.id != id) m,
      ],
    ),
  );

  // The form edits one field at a time. Never reapply a credential from
  // a previous frame when the user keeps typing after an origin change.
  Future<void> editEndpoint(
    String id, {
    String? name,
    String? baseUrl,
    String? apiKey,
    LlmApiKind? kind,
  }) => _update(id, (current) {
    final changed =
        baseUrl != null &&
        baseUrl != current.baseUrl &&
        !LlmProvider.sameOrigin(current.baseUrl, baseUrl);
    return current.copyWith(
      name: name,
      kind: kind,
      baseUrl: baseUrl,
      apiKey: changed ? '' : apiKey,
    );
  });

  Future<void> editModel(
    String providerId,
    String modelId,
    LlmModelConfig Function(LlmModelConfig current) edit,
  ) => _update(
    providerId,
    (p) => p.copyWith(
      models: [
        for (final m in p.models)
          if (m.id == modelId) edit(m) else m,
      ],
    ),
  );

  Future<void> _update(String id, LlmProvider Function(LlmProvider) edit) =>
      _app.updateLlmProviders([
        for (final p in _app.llmProviders)
          if (p.id == id) _applyEdits(p, edit(p)) else p,
      ]);

  // Measurements belong to the endpoint and wire model that were probed.
  // Keep user-set budgets when changing either, and preserve fresh probes.
  LlmProvider _applyEdits(LlmProvider previous, LlmProvider updated) {
    final oldModels = {for (final m in previous.models) m.id: m};
    final endpointChanged =
        previous.baseUrl != updated.baseUrl ||
        previous.apiKey != updated.apiKey;
    return updated.copyWith(
      models: [
        for (final model in updated.models)
          if (oldModels[model.id] case final old?
              when endpointChanged ||
                  old.modelId != model.modelId ||
                  (old.protocol ?? previous.kind) !=
                      (model.protocol ?? updated.kind))
            model.copyWith(
              measuredAt: '',
              measuredMaxOutput: 0,
              measuredContextWindow: 0,
              silentTruncation: false,
            )
          else
            model,
      ],
    );
  }

  LlmEndpointInspector inspectorFor(LlmApiKind kind) =>
      _clients[kind]! as LlmEndpointInspector;

  Future<String?> probe(LlmProvider target) {
    final profile = target.resolve(
      target.models.firstOrNull ??
          const LlmModelConfig(id: 'probe', modelId: ''),
    );
    return _clients[profile.kind]!.probe(profile);
  }

  bool _stillSelected(LlmProviderProfile endpoint) {
    final selected = model;
    final current = provider;
    if (selected == null || current == null) return false;
    final profile = current.resolve(selected);
    return profile.id == endpoint.id &&
        profile.model == endpoint.model &&
        profile.baseUrl == endpoint.baseUrl &&
        profile.apiKey == endpoint.apiKey &&
        profile.kind == endpoint.kind;
  }

  /// Apply only the probe's fields. A concurrent rename or sibling edit
  /// should survive the modal as long as the measured target still exists.
  Future<void> applyMeasurement(
    LlmProviderProfile endpoint,
    LlmModelConfig measured,
  ) async {
    if (!_stillSelected(endpoint)) return;
    await editModel(
      _providerId!,
      model!.id,
      (current) => current.copyWith(
        contextWindow: measured.contextWindow,
        maxOutputTokens: measured.maxOutputTokens,
        measuredAt: measured.measuredAt,
        measuredContextWindow: measured.measuredContextWindow,
        measuredMaxOutput: measured.measuredMaxOutput,
        silentTruncation: measured.silentTruncation,
      ),
    );
  }

  /// Check identity after both the network call and the user's choice.
  Future<void> chooseModel(Future<String?> Function(List<String>) pick) async {
    final selected = model;
    if (selected == null) return;
    final endpoint = provider!.resolve(selected);
    final request = ++_request;
    bool isCurrent() => request == _request && _stillSelected(endpoint);

    List<String> names;
    try {
      names = await _clients[endpoint.kind]!.listModels(endpoint);
    } on LlmException {
      if (isCurrent()) rethrow;
      return;
    }
    if (!isCurrent()) return;
    final picked = await pick(names);
    if (picked == null || !isCurrent()) return;
    await editModel(
      _providerId!,
      selected.id,
      (current) =>
          current.copyWith(modelId: picked, effort: LlmEffort.defaultValue),
    );
  }

  void dispose() {
    _request++;
    for (final client in _clients.values) {
      client.dispose();
    }
  }
}
