import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/agent_tool_pack.dart';
import '../../../models/llm_models.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/panel_widgets.dart';
import '../llm_profile_dialog.dart';
import '../prompt_preset_dialog.dart';
import 'settings_card.dart';

class AssistantSettings extends StatelessWidget {
  const AssistantSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.watch<AppState>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsCard(
          children: [
            SettingsRow(
              title: l10n.llmActiveProfile,
              description: l10n.llmActiveProfileDesc,
              control: appState.llmProfiles.isEmpty
                  ? Text(
                      l10n.llmNoProfiles,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.semantic.muted,
                      ),
                    )
                  : DropdownButton<String>(
                      value: appState.activeLlmProfile?.id,
                      underline: const SizedBox.shrink(),
                      borderRadius: BorderRadius.circular(7),
                      items: [
                        for (final LlmProviderProfile p in appState.llmProfiles)
                          DropdownMenuItem(
                            value: p.id,
                            child: Text(
                              p.name,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                      ],
                      onChanged: (id) {
                        if (id != null) {
                          appState.setActiveLlmProfile(id);
                        }
                      },
                    ),
            ),
            SettingsRow(
              title: l10n.agentConfirmWritesTitle,
              description: l10n.agentConfirmWritesDesc,
              control: AppSwitch(
                value: appState.agentConfirmWrites,
                onChanged: appState.updateAgentConfirmWrites,
              ),
            ),
            SettingsRow(
              title: l10n.agentTokenCapTitle,
              description: l10n.agentTokenCapDesc,
              control: DropdownButton<int>(
                value: appState.agentSessionTokenCap,
                underline: const SizedBox.shrink(),
                borderRadius: BorderRadius.circular(7),
                items: [
                  for (final stop in _tokenCapChoices(
                    appState.agentSessionTokenCap,
                  ))
                    DropdownMenuItem(
                      value: stop,
                      child: Text(
                        _formatTokenCap(l10n, stop),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    appState.updateAgentSessionTokenCap(value);
                  }
                },
              ),
            ),
            SettingsRow(
              title: l10n.promptPresetsTitle,
              description: l10n.promptPresetsDesc,
              control: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () => showPromptPresetsDialog(context),
                icon: const Icon(Icons.bookmark_border, size: 15),
                label: Text(l10n.llmManageAction),
              ),
            ),
            SettingsRow(
              title: l10n.llmManageProfiles,
              description: l10n.llmManageProfilesDesc,
              control: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () => showLlmProfilesDialog(context),
                icon: const Icon(Icons.tune, size: 15),
                label: Text(l10n.llmManageAction),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(bottom: 10, left: 2),
          child: Text(
            l10n.agentToolPacksHint,
            style: TextStyle(fontSize: 12, color: context.semantic.muted),
          ),
        ),
        SettingsCard(
          title: l10n.agentToolPacksTitle,
          children: [
            for (final pack in AgentToolPack.values)
              SettingsRow(
                title: _toolPackTitle(l10n, pack),
                description: _toolPackDesc(l10n, pack),
                control: AppSwitch(
                  value: appState.isAgentToolPackEnabled(pack),
                  onChanged: (value) =>
                      appState.updateAgentToolPack(pack, value),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Offered spend caps for one assistant conversation, 0 = uncapped. Every
/// turn re-sends the whole history, so a 32K-window model burns roughly its
/// window per turn: 1M is only ~35 model turns, which a couple of batch
/// requests can spend. Hence the room above it.
const List<int> _tokenCapStops = [500000, 1000000, 2000000, 5000000];

/// The stops plus whatever is currently stored (a value from an older build
/// must not silently read as one of ours), uncapped last.
List<int> _tokenCapChoices(int current) => [
  ...{..._tokenCapStops, if (current > 0) current}.toList()..sort(),
  0,
];

String _formatTokenCap(AppLocalizations l10n, int value) {
  if (value == 0) return l10n.agentTokenCapUnlimited;
  if (value < 1000000) return '${value ~/ 1000}K';
  final millions = value / 1000000;
  return '${millions.toStringAsFixed(value % 1000000 == 0 ? 0 : 1)}M';
}

/// Switch labels for the optional assistant tool groups. A switch on the enum
/// rather than a field on it: the strings are localized, and the model layer
/// has no business importing l10n.
String _toolPackTitle(AppLocalizations l10n, AgentToolPack pack) =>
    switch (pack) {
      AgentToolPack.tagLibrary => l10n.agentToolPackTagLibraryTitle,
      AgentToolPack.tagTranslation => l10n.agentToolPackTranslationTitle,
      AgentToolPack.mergeRules => l10n.agentToolPackMergeRulesTitle,
    };

String _toolPackDesc(AppLocalizations l10n, AgentToolPack pack) =>
    switch (pack) {
      AgentToolPack.tagLibrary => l10n.agentToolPackTagLibraryDesc,
      AgentToolPack.tagTranslation => l10n.agentToolPackTranslationDesc,
      AgentToolPack.mergeRules => l10n.agentToolPackMergeRulesDesc,
    };
