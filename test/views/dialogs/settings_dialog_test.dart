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

  Future<AppLocalizations> open(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Size size = const Size(1200, 900),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: app,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          locale: locale,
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

  for (final language in ['en', 'zh']) {
    final zh = language == 'zh';
    for (final setting in ['approval', 'budget', 'import']) {
      testWidgets('narrow settings show $setting safeguards in $language', (
        tester,
      ) async {
        final labels = await open(
          tester,
          locale: Locale(language),
          size: const Size(800, 600),
        );
        await tester.tap(
          find.text(
            setting == 'import' ? labels.dataSection : labels.llmSection,
          ),
        );
        await tester.pumpAndSettle();
        final (title, concepts) = switch (setting) {
          'approval' => (
            labels.agentConfirmWritesTitle,
            zh
                ? ['本会话', '改写标注', '删除库内标签或分组', '图像操作', '不包含标签库和词典']
                : [
                    'allow all this conversation',
                    'edits captions',
                    'deletes library tags or groups',
                    'image operations',
                    'undo excludes tag library and dictionary',
                  ],
          ),
          'budget' => (
            labels.agentTokenCapTitle,
            zh
                ? ['累计', '下次', '压缩历史', '最近 4 张图片']
                : [
                    'total tokens',
                    'next',
                    'compact history',
                    '4 most recent images',
                  ],
          ),
          _ => (
            labels.dataImportTitle,
            zh
                ? ['跨来源', '旧密钥会被清除', '重新输入新地址对应的密钥']
                : [
                    'provider origin',
                    'old key is cleared',
                    'key for the new address',
                  ],
          ),
        };
        final row = find.widgetWithText(SettingsRow, title);
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        final copy = tester.widget<SettingsRow>(row).description;
        final description = find.descendant(of: row, matching: find.text(copy));
        final visibleText = tester
            .widget<Text>(description)
            .data!
            .toLowerCase();
        for (final concept in concepts) {
          expect(visibleText, contains(concept));
        }
        expect(description.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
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
