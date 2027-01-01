import 'dart:async';

import 'package:dataset_training_tool/l10n/app_localizations.dart';
import 'package:dataset_training_tool/l10n/delegates.dart';
import 'package:dataset_training_tool/models/llm_models.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/theme/app_theme.dart';
import 'package:dataset_training_tool/views/dialogs/llm_profile_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<AppState> openModel(
    WidgetTester tester,
    String locale,
    Brightness brightness,
  ) async {
    tester.view.physicalSize = const Size(1400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final app = AppState(SettingsService());
    await app.loadSettings();
    await app.updateLlmProviders([
      const LlmProvider(
        id: 'p',
        name: 'Provider',
        baseUrl: 'https://example.test/v1',
        models: [
          LlmModelConfig(
            id: 'm',
            modelId: 'gemini-3.8-flash',
            displayName: 'Test Model',
            measuredAt: '2027-01-01',
            measuredMaxOutput: 2048,
            measuredContextWindow: 32768,
            silentTruncation: true,
          ),
        ],
      ),
    ]);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          locale: Locale(locale),
          theme: buildAppTheme(brightness, accent: AppAccentChoice.violet),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showLlmProfilesDialog(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test Model'));
    await tester.pumpAndSettle();
    addTearDown(app.dispose);
    return app;
  }

  Future<Completer<http.Response>> fetchModels(WidgetTester tester) async {
    final pending = Completer<http.Response>();
    final fetch = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Fetch model list'),
    );
    http.runWithClient(
      fetch.onPressed!,
      () => MockClient((_) => pending.future),
    );
    await tester.pump();
    return pending;
  }

  for (final preset in [true, false]) {
    testWidgets(
      '${preset ? "preset" : "manual URL"} isolates credentials across origins',
      (tester) async {
        final app = await openModel(tester, 'en', Brightness.dark);
        await tester.tap(find.text('Edit'));
        await tester.pumpAndSettle();
        final keyField = find.byWidgetPredicate(
          (w) => w is TextField && w.obscureText,
        );
        await tester.enterText(keyField, 'fake-old-key');
        await tester.pumpAndSettle();
        expect(app.activeLlmProfile!.apiKey, 'fake-old-key');
        if (preset) {
          await tester.tap(find.text('DeepSeek'));
        } else {
          final url = find.widgetWithText(
            TextField,
            app.llmProviders.single.baseUrl,
          );
          await tester.enterText(url, 'https://other.test/v1');
        }
        await tester.pumpAndSettle();
        final requests = <http.Request>[];
        Future<void> probe() async {
          final button = find.widgetWithText(TextButton, 'Test connection');
          http.runWithClient(
            tester.widget<TextButton>(button).onPressed!,
            () => MockClient((req) async {
              requests.add(req);
              return http.Response('{"choices":[]}', 200);
            }),
          );
          await tester.pumpAndSettle();
        }

        await probe();
        expect(
          requests.single.url.host,
          preset ? 'api.deepseek.com' : 'other.test',
        );
        expect(requests.single.headers['Authorization'], isNull);
        expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
        expect(app.activeLlmProfile!.apiKey, isEmpty);
        final restored = AppState(SettingsService());
        addTearDown(restored.dispose);
        await restored.loadSettings();
        expect(restored.llmProviders.single.apiKey, isEmpty);
        await tester.enterText(keyField, 'fake-new-key');
        await tester.pumpAndSettle();
        await probe();
        expect(requests.last.headers['Authorization'], 'Bearer fake-new-key');
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('same-frame model edits cannot restore a stale probe', (
    tester,
  ) async {
    final app = await openModel(tester, 'en', Brightness.dark);
    LlmModelConfig current() => app.llmProviders.single.models.single;
    await tester.showKeyboard(
      find.widgetWithText(TextField, current().modelId),
    );
    tester.testTextInput.enterText('other-');
    await tester.idle();
    expect(current().measuredMaxOutput, 0);
    // Send the next platform edit before Flutter rebuilds the old form.
    tester.testTextInput.enterText('other-1');
    await tester.pumpAndSettle();
    expect(current().modelId, 'other-1');
    expect(current().measuredMaxOutput, 0);
    expect(current().measuredContextWindow, 0);
    expect(current().hasMeasurement, isFalse);
    expect(current().silentTruncation, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('editing a tested endpoint removes its completed status', (
    tester,
  ) async {
    final app = await openModel(tester, 'en', Brightness.dark);
    final button = find.widgetWithText(TextButton, 'Test connection');
    http.runWithClient(
      tester.widget<TextButton>(button).onPressed!,
      () => MockClient((_) async => http.Response('{"choices":[]}', 200)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Connection OK'), findsOneWidget);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final url = find.widgetWithText(TextField, app.llmProviders.single.baseUrl);
    await tester.ensureVisible(url);
    await tester.enterText(url, 'https://new.test/v1');
    await tester.pumpAndSettle();
    expect(app.llmProviders.single.baseUrl, 'https://new.test/v1');
    expect(find.textContaining('Connection OK'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  for (final switchProvider in [false, true]) {
    testWidgets(
      'a connection reply belongs to its original ${switchProvider ? "provider" : "endpoint"}',
      (tester) async {
        final app = await openModel(tester, 'en', Brightness.dark);
        final original = app.llmProviders.single;
        final pending = Completer<http.Response>();
        final button = find.widgetWithText(TextButton, 'Test connection');
        http.runWithClient(
          tester.widget<TextButton>(button).onPressed!,
          () => MockClient((_) => pending.future),
        );
        await tester.pump();
        expect(tester.widget<TextButton>(button).onPressed, isNull);
        if (switchProvider) {
          await app.updateLlmProviders([
            original,
            const LlmProvider(
              id: 'next',
              name: 'Second',
              baseUrl: 'https://second.test',
            ),
          ]);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Second'));
        } else {
          await app.updateLlmProviders([
            original.copyWith(baseUrl: 'https://other.test'),
          ]);
        }
        await tester.pumpAndSettle();
        pending.complete(http.Response('{"choices":[]}', 200));
        await tester.pumpAndSettle();
        expect(find.textContaining('Connection OK'), findsNothing);
        final retry = tester.widget<TextButton>(button);
        http.runWithClient(
          retry.onPressed!,
          () => MockClient((_) async => http.Response('{"choices":[]}', 200)),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Connection OK'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('only the latest model request can open a picker', (
    tester,
  ) async {
    final app = await openModel(tester, 'en', Brightness.dark);
    final old = await fetchModels(tester);
    final latest = await fetchModels(tester);
    old.complete(http.Response('{"data":[{"id":"stale"}]}', 200));
    await tester.pumpAndSettle();
    expect(find.text('stale'), findsNothing);
    latest.complete(http.Response('{"data":[{"id":"fresh"}]}', 200));
    await tester.pumpAndSettle();
    // The target can change while the picker itself is open.
    final provider = app.llmProviders.single;
    await app.updateLlmProviders([
      provider.copyWith(baseUrl: 'https://other.test'),
    ]);
    await tester.pump();
    await tester.tap(find.text('fresh'));
    await tester.pumpAndSettle();
    expect(app.llmProviders.single.baseUrl, 'https://other.test');
    expect(app.llmProviders.single.models.single.modelId, 'gemini-3.8-flash');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('endpoint edits invalidate measurements for all its models', (
    tester,
  ) async {
    final app = await openModel(tester, 'en', Brightness.dark);
    final provider = app.llmProviders.single;
    await app.updateLlmProviders([
      provider.copyWith(
        models: [
          ...provider.models,
          const LlmModelConfig(
            id: 'sibling',
            modelId: 'sibling',
            measuredMaxOutput: 512,
          ),
        ],
      ),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final url = find.widgetWithText(TextField, provider.baseUrl);
    await tester.ensureVisible(url);
    await tester.enterText(url, 'https://other.test/v1');
    await tester.pumpAndSettle();
    expect(app.llmProviders.single.baseUrl, 'https://other.test/v1');
    expect(app.llmProviders.single.models.map((m) => m.measuredMaxOutput), [
      0,
      0,
    ]);
    await tester.pumpWidget(const SizedBox());
  });

  for (final removeTarget in [false, true]) {
    testWidgets(
      removeTarget
          ? 'a late model list cannot restore a deleted model'
          : 'picking a model preserves edits made during the request',
      (tester) async {
        final app = await openModel(tester, 'en', Brightness.dark);
        final pending = await fetchModels(tester);
        final provider = app.llmProviders.single;
        await app.updateLlmProviders([
          provider.copyWith(
            name: 'Renamed',
            models: [
              if (!removeTarget)
                provider.models.single.copyWith(displayName: 'Edited'),
              const LlmModelConfig(id: 'other', modelId: 'other-model'),
            ],
          ),
        ]);
        await tester.pump();
        pending.complete(http.Response('{"data":[{"id":"new-model"}]}', 200));
        await tester.pumpAndSettle();
        if (!removeTarget) {
          await tester.tap(find.text('new-model'));
          await tester.pumpAndSettle();
          final updated = app.llmProviders.single;
          expect(updated.name, 'Renamed');
          expect(updated.models.first.displayName, 'Edited');
          expect(updated.models.first.modelId, 'new-model');
          expect(updated.models.first.hasMeasurement, isFalse);
          expect(updated.models.first.measuredMaxOutput, 0);
          expect(updated.models.first.measuredContextWindow, 0);
          expect(updated.models.first.silentTruncation, isFalse);
          expect(updated.models.first.maxOutputTokens, 4096);
        } else {
          expect(find.text('new-model'), findsNothing);
        }
        expect(app.llmProviders.single.models.last.id, 'other');
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final locale in ['en', 'zh']) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '$locale $brightness model dropdowns use the theme and persist changes',
        (tester) async {
          final app = await openModel(tester, locale, brightness);
          final fieldContext = tester.element(
            find.byType(DropdownButtonFormField<LlmApiKind>),
          );
          final l10n = AppLocalizations.of(fieldContext)!;
          final theme = Theme.of(fieldContext);
          final semantic = fieldContext.semantic;

          void expectThemedDropdown<T>(String label) {
            final field = find.byType(DropdownButtonFormField<T>);
            final dropdown = tester.widget<DropdownButton<T>>(
              find.descendant(
                of: field,
                matching: find.byType(DropdownButton<T>),
              ),
            );
            expect(dropdown.style!.fontSize, AppText.base);
            expect(dropdown.style!.color, theme.colorScheme.onSurface);
            expect(dropdown.dropdownColor, semantic.raised);
            expect(dropdown.iconEnabledColor, semantic.muted);
            expect(
              dropdown.borderRadius,
              BorderRadius.circular(AppRadii.control),
            );
            final decoration = tester
                .widget<InputDecorator>(
                  find.descendant(
                    of: field,
                    matching: find.byType(InputDecorator),
                  ),
                )
                .decoration;
            expect(decoration.labelText, isNull);
            expect(decoration.filled, isTrue);
            expect(decoration.fillColor, theme.inputDecorationTheme.fillColor);
            expect(
              decoration.enabledBorder,
              theme.inputDecorationTheme.enabledBorder,
            );
            final labelText = tester.widget<Text>(find.text(label));
            expect(labelText.style!.fontSize, AppText.secondary);
            expect(labelText.style!.color, semantic.muted);
          }

          expectThemedDropdown<LlmApiKind>(l10n.llmProtocol);
          expectThemedDropdown<LlmEffort>(l10n.llmEffort);
          expectThemedDropdown<LlmReasoningDialect>(l10n.llmReasoningDialect);
          final dialect = find.byType(
            DropdownButtonFormField<LlmReasoningDialect>,
          );
          await tester.ensureVisible(dialect);
          await tester.tap(dialect);
          await tester.pumpAndSettle();
          await tester.tap(find.text('DeepSeek').last);
          await tester.pumpAndSettle();
          expect(
            app.llmProviders.single.models.single.reasoningDialect,
            LlmReasoningDialect.deepseek,
          );
          final protocol = find.byType(DropdownButtonFormField<LlmApiKind>);
          await tester.ensureVisible(protocol);
          await tester.tap(protocol);
          await tester.pumpAndSettle();
          expect(find.text('Chat Completions'), findsWidgets);
          expect(find.text('Responses'), findsOneWidget);
          expect(find.text('Messages (Anthropic)'), findsOneWidget);
          await tester.tap(find.text('Gemini').last);
          await tester.pumpAndSettle();
          expect(
            app.llmProviders.single.models.single.protocol,
            LlmApiKind.gemini,
          );
          final effort = find.byType(DropdownButtonFormField<LlmEffort>);
          await tester.ensureVisible(effort);
          await tester.tap(effort);
          await tester.pumpAndSettle();
          expect(find.text('xhigh'), findsNothing);
          expect(
            DefaultTextStyle.of(
              tester.element(find.text('high').last),
            ).style.fontSize,
            AppText.base,
          );
          await tester.tap(find.text('high').last);
          await tester.pumpAndSettle();
          expect(app.activeLlmProfile!.effort, LlmEffort.high);
          expect(app.activeLlmProfile!.kind, LlmApiKind.gemini);
          final loaded = AppState(SettingsService());
          await loaded.loadSettings();
          expect(
            loaded.llmProviders.single.models.single.effort,
            LlmEffort.high,
          );
          expect(
            loaded.llmProviders.single.models.single.protocol,
            LlmApiKind.gemini,
          );
          await tester.pumpWidget(const SizedBox());
          loaded.dispose();
        },
      );
    }
  }
}
