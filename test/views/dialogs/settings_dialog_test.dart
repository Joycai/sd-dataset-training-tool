import 'package:dataset_training_tool/l10n/app_localizations.dart';
import 'package:dataset_training_tool/l10n/delegates.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/theme/app_theme.dart';
import 'package:dataset_training_tool/views/dialogs/settings/settings_card.dart';
import 'package:dataset_training_tool/views/dialogs/settings_dialog.dart';
import 'package:dataset_training_tool/widgets/panel_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SettingsService settings;
  late AppState app;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = SettingsService();
    app = AppState(settings);
    await app.loadSettings();
  });
  tearDown(() => app.dispose());

  Future<AppLocalizations> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSettingsDialog(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return AppLocalizations.of(tester.element(find.byType(SettingsView)))!;
  }

  testWidgets(
    'switching sections keeps immediate changes and cancelling reset preserves them',
    (tester) async {
      app.beforeSettingsReset = () async =>
          fail('cancel must leave the dataset open');
      await app.updateAgentSessionTokenCap(750000);
      final l10n = await open(tester);
      final previous = app.autoSave;
      await tester.tap(find.text(l10n.datasetSection));
      await tester.pumpAndSettle();
      final autoSave = find.descendant(
        of: find.widgetWithText(SettingsRow, l10n.autoSaveTitle),
        matching: find.byType(AppSwitch),
      );
      await tester.tap(autoSave);
      await tester.pumpAndSettle();
      expect(await settings.loadAutoSave(), !previous);
      await tester.tap(find.text(l10n.llmSection));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DropdownButton<int>>(find.byType(DropdownButton<int>))
            .value,
        750000,
      );
      await tester.tap(find.text(l10n.aboutSection));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.resetAction));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.datasetSection));
      await tester.pumpAndSettle();
      expect(tester.widget<AppSwitch>(autoSave).value, !previous);
      expect(await settings.loadAgentSessionTokenCap(), 750000);
    },
  );

  testWidgets(
    'opening the dictionary replaces settings outside the workbench',
    (tester) async {
      final l10n = await open(tester);
      await tester.tap(find.text(l10n.datasetSection));
      await tester.pumpAndSettle();
      final action = find.text(l10n.tagDictionaryOpenAction);
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byType(SettingsView, skipOffstage: false), findsNothing);
      expect(find.text(l10n.dictManagerTitle), findsOneWidget);
      expect(find.text(l10n.dictDatasetOnly), findsNothing);
      await tester.tap(find.byTooltip(l10n.close));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    },
  );
}
