import 'dart:io';

import 'package:dataset_training_tool/l10n/app_localizations.dart';
import 'package:dataset_training_tool/l10n/delegates.dart';
import 'package:dataset_training_tool/models/data_bundle.dart';
import 'package:dataset_training_tool/models/llm_models.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/services/tag_dictionary_service.dart';
import 'package:dataset_training_tool/services/tag_translation_service.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/state/data_transfer.dart';
import 'package:dataset_training_tool/theme/app_theme.dart';
import 'package:dataset_training_tool/views/dialogs/data_transfer_dialog.dart';
import 'package:dataset_training_tool/views/dialogs/settings_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/pump_until.dart';

void main() {
  late Directory temp;
  late AppState appState;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    temp = await Directory.systemTemp.createTemp('data_transfer_dialog_');
    appState = AppState(
      SettingsService(),
      tagDictionary: TagDictionaryService(storageDirectory: () async => temp),
      tagTranslations: TagTranslationService(
        storageDirectory: () async => temp,
      ),
    );
    await appState.loadSettings();
    await appState.tagTranslations.load('en');
  });

  tearDown(() async {
    appState.dispose();
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  Widget harness(
    Widget Function(BuildContext context) body, {
    Locale locale = const Locale('en'),
  }) => ChangeNotifierProvider.value(
    value: appState,
    child: MaterialApp(
      theme: buildAppTheme(Brightness.dark),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(body: Builder(builder: body)),
    ),
  );

  testWidgets('settings has a data section with export and import', (
    tester,
  ) async {
    await tester.pumpWidget(harness((_) => const SettingsView()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Data'));
    await tester.pumpAndSettle();

    expect(find.text('Export data'), findsOneWidget);
    expect(find.text('Import data'), findsOneWidget);
    expect(find.text('Export…'), findsOneWidget);
    expect(find.text('Import…'), findsOneWidget);
  });

  testWidgets('the export picker counts what each section holds', (
    tester,
  ) async {
    await appState.updateLlmProviders([
      const LlmProvider(
        id: 'p',
        name: 'OpenAI',
        models: [
          LlmModelConfig(id: 'a', modelId: 'gpt-5'),
          LlmModelConfig(id: 'b', modelId: 'gpt-5-mini'),
        ],
      ),
    ]);
    await appState.addCommonTags(['long_hair', 'blue_eyes']);
    await appState.createPromptPreset(title: 'cleanup');

    await tester.pumpWidget(
      harness(
        (context) => TextButton(
          onPressed: () => showDataExportDialog(context),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('1 backends · 2 models'), findsOneWidget);
    expect(
      find.text(
        '2 tags · 0 groups · 0 custom tags · 0 translations '
        '· 0 danbooru records',
      ),
      findsOneWidget,
    );
    expect(find.text('1 presets'), findsOneWidget);
    // The key sub-option only exists while its section is selected, and the
    // plain-text warning must be on screen before the file is written.
    expect(find.text('Include API keys'), findsOneWidget);

    await tester.tap(find.text('AI backends'));
    await tester.pumpAndSettle();
    expect(find.text('Include API keys'), findsNothing);

    // With nothing selected there is nothing to write, so no file dialog.
    await tester.tap(find.text('Tag library'));
    await tester.tap(find.text('Prompt presets'));
    await tester.pumpAndSettle();
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Export'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('import reports what it changed and leaves the rest alone', (
    tester,
  ) async {
    // A bundle written by a different install.
    final source = AppState(
      SettingsService(),
      tagDictionary: TagDictionaryService(storageDirectory: () async => temp),
      tagTranslations: TagTranslationService(
        storageDirectory: () async => temp,
      ),
    );
    SharedPreferences.setMockInitialValues({});
    await source.loadSettings();
    await source.createPromptPreset(title: 'from file', content: 'body');
    final text = (await DataTransfer(
      source,
    ).collect(sections: {DataSection.promptPresets})).encode();
    source.dispose();

    await tester.pumpWidget(
      harness(
        (context) => TextButton(
          onPressed: () => runDataImport(context, text),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Sections the file does not carry are shown but cannot be selected.
    expect(find.text('Not in this file'), findsNWidgets(2));
    expect(find.text('1 presets'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Import'));
    await tester.pumpAndSettle();

    expect(find.text('Prompt presets: 1 added, 0 updated'), findsOneWidget);
    expect(appState.promptPresets.single.title, 'from file');
    expect(appState.llmProviders, isEmpty);
  });

  for (final language in ['en', 'zh']) {
    testWidgets(
      'a partial export can be cancelled before saving in $language',
      (tester) async {
        await tester.pumpWidget(
          harness(
            (context) => TextButton(
              onPressed: () => showDataExportDialog(context),
              child: const Text('open'),
            ),
            locale: Locale(language),
          ),
        );
        final l10n = AppLocalizations.of(tester.element(find.text('open')))!;
        final ready = await tester.runAsync(() async {
          await File('${temp.path}/fr.json').writeAsString('{');
          await File('${temp.path}/zh.json').writeAsString('{"cat":"猫"}');
          await tester.tap(find.text('open'));
          await pumpUntilReal(
            tester,
            () => find
                .text(l10n.dataSectionTagLibrarySummary(0, 0, 0, 1, 0))
                .evaluate()
                .isNotEmpty,
            reason: 'readable glossary preview',
          );
          return true;
        });
        if (ready != true) return;
        await tester.pumpAndSettle();
        final warned = await tester.runAsync(() async {
          await tester.tap(
            find.widgetWithText(FilledButton, l10n.dataExportConfirm),
          );
          await pumpUntilReal(
            tester,
            () => find.text(l10n.dataExportPartial).evaluate().isNotEmpty,
            reason: 'partial export confirmation',
          );
          return true;
        });
        if (warned != true) return;
        await tester.pumpAndSettle();
        expect(
          find.textContaining('fr — ${l10n.dataExportBadGlossary}'),
          findsOneWidget,
        );
        expect(find.textContaining('zh — '), findsNothing);
        await tester.tap(find.text(l10n.cancel));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'cross-origin overwrite warns about removed keys in $language',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 600));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        const original = LlmProvider(
          id: 'a',
          name: 'Example',
          baseUrl: 'https://old.example.test',
          apiKey: 'fake-key',
        );
        await appState.updateLlmProviders([original]);
        final bundle = DataBundle(
          providers: [
            original.copyWith(baseUrl: 'https://new.example.test', apiKey: ''),
          ],
        );
        await tester.pumpWidget(
          harness(
            (context) => TextButton(
              onPressed: () => runDataImport(context, bundle.encode()),
              child: const Text('open'),
            ),
            locale: Locale(language),
          ),
        );
        final l10n = AppLocalizations.of(tester.element(find.text('open')))!;
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final zh = language == 'zh';
        expect(
          find.textContaining(zh ? '仅保留同源地址' : 'only for the same origin'),
          findsOneWidget,
        );
        final warning = find.textContaining(
          zh ? '协议、主机或端口' : 'scheme, host or port',
        );
        await tester.ensureVisible(warning);
        await tester.pumpAndSettle();
        expect(warning.hitTestable(), findsOneWidget);
        expect(appState.llmProviders.single.apiKey, original.apiKey);
        await tester.tap(find.text(l10n.dataImportModeOverwrite));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(FilledButton, l10n.dataImportConfirm),
        );
        await tester.pumpAndSettle();
        expect(
          appState.llmProviders.single.baseUrl,
          'https://new.example.test',
        );
        expect(appState.llmProviders.single.apiKey, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('a file that is not an export is refused', (tester) async {
    await tester.pumpWidget(
      harness(
        (context) => TextButton(
          onPressed: () => runDataImport(context, '{"version":1,"groups":[]}'),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Import failed'), findsOneWidget);
    // No picker dialog behind the snackbar.
    expect(find.text('Import'), findsNothing);
  });
}
