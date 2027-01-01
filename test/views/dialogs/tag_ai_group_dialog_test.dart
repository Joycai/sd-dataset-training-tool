import 'dart:convert';

import 'package:dataset_training_tool/l10n/app_localizations.dart';
import 'package:dataset_training_tool/l10n/delegates.dart';
import 'package:dataset_training_tool/models/llm_models.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/services/tag_ai_group.dart';
import 'package:dataset_training_tool/services/tag_translation_service.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/theme/app_theme.dart';
import 'package:dataset_training_tool/views/dialogs/tag_ai_group_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pumps a column of proposal rows at a fixed width.
Widget _harness(List<(String tag, String? gloss, String group)> rows) =>
    MaterialApp(
      theme: buildAppTheme(Brightness.dark),
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (tag, gloss, group) in rows)
                  AiGroupSuggestionRow(
                    key: ValueKey(tag),
                    suggestion: TagGroupSuggestion(tag: tag, group: group),
                    gloss: gloss,
                    isNewGroup: false,
                    newBadge: 'new',
                    acceptTooltip: 'ok',
                    rejectTooltip: 'no',
                    enabled: true,
                    onAccept: () {},
                    onReject: () {},
                  ),
              ],
            ),
          ),
        ),
      ),
    );

// Reproduces a 4096-token endpoint where the original 40-tag request
// could fit its prompt but left just one output token for file_tags.
class _LongGlossary extends TagTranslationService {
  @override
  String get languageCode => 'zh';
  @override
  String glossFor(String tag) =>
      '字' * (int.parse(tag.substring(3)) < 33 ? 51 : 50);
}

void main() {
  for (final nearLimit in [false, true]) {
    testWidgets(
      nearLimit
          ? 'a nearly full prompt is split with room for tool responses'
          : 'skipping an oversized tag still lets the user apply a placement',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final app = AppState(
          SettingsService(),
          tagTranslations: nearLimit ? _LongGlossary() : null,
        );
        final tags = nearLimit
            ? [for (var i = 0; i < 40; i++) 'tag$i']
            : ['boots', '字' * 4000];
        addTearDown(app.dispose);
        await app.loadSettings();
        await app.addCommonTags(nearLimit ? tags : ['boots']);
        await app.updateLlmProviders([
          const LlmProvider(
            id: 'p',
            name: 'Test',
            baseUrl: 'https://test.example/v1',
            models: [
              LlmModelConfig(id: 'm', modelId: 'small', contextWindow: 4096),
            ],
          ),
        ]);
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: app,
            child: MaterialApp(
              locale: const Locale('en'),
              theme: buildAppTheme(Brightness.dark),
              localizationsDelegates: appLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showAiGroupingDialog(context, tags: tags),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final start = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Start'),
        );
        final budgets = <int>[];
        await tester.runAsync(
          () => http.runWithClient(
            start.onPressed! as Future<void> Function(),
            () => MockClient((request) async {
              budgets.add(jsonDecode(request.body)['max_tokens'] as int);
              final tag = nearLimit
                  ? (budgets.length == 1 ? 'tag0' : 'tag20')
                  : 'boots';
              final delta = {
                'choices': [
                  {
                    'delta': {
                      'content': '[{"tag":"$tag","group":"Test clothing"}]',
                    },
                    'finish_reason': 'stop',
                  },
                ],
              };
              return http.Response(
                'data: ${jsonEncode(delta)}\n\ndata: [DONE]\n\n',
                200,
                headers: {'content-type': 'text/event-stream'},
              );
            }),
          ),
        );
        await tester.pumpAndSettle();
        if (nearLimit) {
          expect(budgets, hasLength(2));
          expect(budgets, everyElement(greaterThan(400)));
          expect(find.byType(AiGroupSuggestionRow), findsNWidgets(2));
          await tester.pumpWidget(const SizedBox());
          return;
        }
        expect(budgets, hasLength(1));
        expect(find.textContaining('Skipped 1 tag'), findsWidgets);
        final accept = find.descendant(
          of: find.byType(AiGroupSuggestionRow),
          matching: find.byIcon(Icons.check),
        );
        await tester.ensureVisible(accept);
        await tester.tap(accept);
        await tester.pumpAndSettle();
        expect(
          app.tagGroups.where((g) => g.name == 'Test clothing').single.tags,
          contains('boots'),
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('the accept/reject pair is right-aligned across rows', (
    tester,
  ) async {
    // The regression: the buttons used to follow a `Spacer()` that shared the
    // free space with three sibling `Flexible`s, so they landed at a position
    // that moved with the tag's length — visibly ragged down the list.
    await tester.pumpWidget(
      _harness([
        ('a', null, 'G'),
        ('shirai_hinako', '白井日菜子', '角色'),
        ('blue_sailor_collar', '蓝色水手领', '服装'),
        ('sketch', '草图', '画面构成'),
      ]),
    );
    await tester.pumpAndSettle();

    final rights = tester
        .widgetList<Icon>(find.byIcon(Icons.check))
        .map((icon) => tester.getTopRight(find.byWidget(icon)).dx)
        .toList();

    expect(rights, hasLength(4));
    for (final right in rights) {
      expect(right, closeTo(rights.first, 0.5));
    }
  });

  testWidgets('a very long tag does not push the buttons off the row', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness([
        ('short', null, 'G'),
        (
          'a_very_long_tag_name_that_would_otherwise_overflow_the_row' * 2,
          '同样很长的一段译文用来占满整行宽度',
          '一个名字也很长的分组',
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final rights = tester
        .widgetList<Icon>(find.byIcon(Icons.close))
        .map((icon) => tester.getTopRight(find.byWidget(icon)).dx)
        .toList();
    expect(rights.last, closeTo(rights.first, 0.5));
  });
}
