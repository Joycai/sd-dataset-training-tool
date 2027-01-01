import 'dart:async';

import 'package:dataset_training_tool/models/llm_models.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/state/llm_profile_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const model = LlmModelConfig(id: 'a', modelId: 'alpha');
  const provider = LlmProvider(
    id: 'p',
    name: 'Provider',
    baseUrl: 'https://example.test/v1',
    models: [model],
  );
  late AppState app;
  late LlmProfileEditor editor;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    app = AppState(SettingsService());
    await app.loadSettings();
    await app.updateLlmProviders([provider]);
    editor = LlmProfileEditor(app)..select(provider.id, model.id);
  });

  tearDown(() {
    editor.dispose();
    app.dispose();
  });

  test('only the same HTTP origin can keep an endpoint key', () async {
    const key = 'fake-old-key';
    for (final url in [
      'https://other.test/v1',
      'https://example.test:8080',
      'http://example.test',
      'https://',
      'not a URL',
      '',
    ]) {
      await app.updateLlmProviders([provider.copyWith(apiKey: key)]);
      await editor.editEndpoint(
        provider.id,
        baseUrl: 'https://EXAMPLE.test:443/v2',
      );
      expect(editor.provider!.apiKey, key);
      await editor.editEndpoint(provider.id, baseUrl: url);
      expect(editor.provider!.apiKey, isEmpty, reason: url);
    }
  });

  test(
    'endpoint edits preserve newly added models and deleted rows stay deleted',
    () async {
      final sibling = await editor.addModel(provider.id);
      await editor.editEndpoint(provider.id, name: 'Renamed');
      expect(editor.provider!.models.map((m) => m.id), ['a', sibling]);
      await editor.deleteModel(provider.id, model.id);
      await editor.editModel(
        provider.id,
        model.id,
        (current) => current.copyWith(displayName: 'late'),
      );
      expect(editor.provider!.models.single.id, sibling);
      expect(editor.model, isNull);
      expect(editor.provider!.name, 'Renamed');
    },
  );

  test(
    'measurements merge with current model edits and reject old endpoints',
    () async {
      final endpoint = provider.resolve(model);
      final measured = model.copyWith(
        measuredAt: '2027-01-01',
        measuredMaxOutput: 8192,
        maxOutputTokens: 8192,
      );
      await editor.editModel(
        provider.id,
        model.id,
        (current) => current.copyWith(displayName: 'new'),
      );
      await editor.applyMeasurement(endpoint, measured);
      expect(editor.model!.displayName, 'new');
      expect(editor.model!.measuredMaxOutput, 8192);
      await editor.editEndpoint(provider.id, apiKey: 'replacement');
      await editor.applyMeasurement(endpoint, measured);
      expect(editor.model!.hasMeasurement, isFalse);
      expect(editor.model!.maxOutputTokens, 8192);
    },
  );

  test(
    'leaving and reselecting a model invalidates a pending picker',
    () async {
      final opened = Completer<void>();
      final choice = Completer<String>();
      final request = http.runWithClient(
        () => editor.chooseModel((names) {
          expect(names, ['beta']);
          opened.complete();
          return choice.future;
        }),
        () => MockClient(
          (_) async => http.Response('{"data":[{"id":"beta"}]}', 200),
        ),
      );
      await opened.future;
      editor.select(provider.id);
      editor.select(provider.id, model.id);
      choice.complete('beta');
      await request;
      expect(editor.model!.modelId, 'alpha');
    },
  );
}
