import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_info.dart';
import '../../l10n/app_localizations.dart';
import '../../models/agent_tool_pack.dart';
import '../../models/llm_models.dart';
import '../../models/tag_translation.dart';
import '../../services/external_url_opener.dart';
import '../../services/font_service.dart';
import '../../services/tag_dictionary_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/platform_shortcuts.dart';
import '../../widgets/panel_widgets.dart';
import 'caption_type_dialog.dart';
import 'data_transfer_dialog.dart';
import 'llm_profile_dialog.dart';
import 'prompt_preset_dialog.dart';
import 'tag_dictionary_dialog.dart';

/// Opens settings as a fixed-size modal, macOS System Settings style: a
/// source list on the left, one group of cards at a time on the right.
///
/// A dialog rather than a second OS window (which the spec's "860x640
/// window" would otherwise imply): a real window would have to rebuild the
/// whole provider tree and the settings service in a second engine, for a
/// surface the user opens, changes one thing in, and closes.
Future<void> showSettingsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _SettingsDialog(),
  );
}

class _SettingsDialog extends StatelessWidget {
  const _SettingsDialog();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860, maxHeight: 640),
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
                        l10n.settings,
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
              const Expanded(child: SettingsView()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings, grouped into cards: appearance, dataset behavior, the
/// assistant, and about. Each row pairs the control with a one-line
/// description.
class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  _SettingsSection _section = _SettingsSection.appearance;

  String _accentLabel(AppLocalizations l10n, AppAccentChoice choice) =>
      switch (choice) {
        AppAccentChoice.teal => l10n.accentTeal,
        AppAccentChoice.blue => l10n.accentBlue,
        AppAccentChoice.indigo => l10n.accentIndigo,
        AppAccentChoice.violet => l10n.accentViolet,
        AppAccentChoice.rose => l10n.accentRose,
        AppAccentChoice.green => l10n.accentGreen,
      };

  String _fontLabel(AppLocalizations l10n, AppFontChoice choice) =>
      switch (choice) {
        AppFontChoice.system => l10n.fontSystem,
        AppFontChoice.harmony => l10n.fontHarmony,
        AppFontChoice.misans => l10n.fontMiSans,
      };

  Future<void> _selectFont(AppFontChoice choice) async {
    final appState = context.read<AppState>();
    final fonts = appState.fontService;
    final l10n = AppLocalizations.of(context)!;

    // 系统字体或本次会话已注册的字体：直接切换。
    if (choice == AppFontChoice.system || fonts.isLoaded(choice)) {
      await appState.updateFontChoice(choice);
      return;
    }
    // 磁盘上已有（此前下载过但本次启动未激活）：注册即可，绝不重复提示下载。
    if (fonts.isDownloadedSync(choice)) {
      await fonts.loadIfDownloaded(choice);
      await appState.updateFontChoice(choice);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.fontDownloadConfirmTitle),
        content: Text(
          l10n.fontDownloadConfirmContent(_fontLabel(l10n, choice)),
        ),
        actions: [
          TextButton(
            child: Text(l10n.cancel),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          TextButton(
            child: Text(l10n.fontDownloadAction),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FontDownloadDialog(
        choice: choice,
        title: l10n.fontDownloadingTitle(_fontLabel(l10n, choice)),
      ),
    );
    if (ok == true && mounted) {
      await context.read<AppState>().updateFontChoice(choice);
    }
  }

  /// 用系统默认浏览器打开项目主页。打不开不致命,行内已显示完整链接可手动复制。
  Future<void> _openRepository() =>
      openExternalUrl(Uri.parse(AppInfo.repositoryUrl));

  Future<void> _downloadFullTagDictionary() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<AppState>().tagDictionary.downloadFullDictionary();
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.tagDictionaryDownloadFailed('$e'))),
      );
    }
  }

  Future<void> _showResetConfirmationDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.resetSettingsConfirmationTitle),
        content: Text(l10n.resetSettingsConfirmationContent),
        actions: [
          TextButton(
            child: Text(l10n.cancel),
            onPressed: () => Navigator.of(context).pop(false),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.confirm),
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<AppState>().resetSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final appState = context.watch<AppState>();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsSidebar(
          section: _section,
          onSelect: (value) => setState(() => _section = value),
        ),
        Container(width: 1, color: semantic.line),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_section == _SettingsSection.appearance)
                  _SettingsCard(
                    children: [
                      _SettingsRow(
                        title: l10n.language,
                        description: l10n.languageDesc,
                        control: DropdownButton<Locale>(
                          value: appState.currentLocale,
                          underline: const SizedBox.shrink(),
                          borderRadius: BorderRadius.circular(7),
                          items: const [
                            DropdownMenuItem(
                              value: Locale('en'),
                              child: Text(
                                'English',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                            DropdownMenuItem(
                              value: Locale('zh'),
                              child: Text(
                                '中文（简体）',
                                style: TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                          onChanged: (locale) {
                            if (locale != null) {
                              appState.updateLocale(locale);
                            }
                          },
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.fontTitle,
                        description: l10n.fontDesc,
                        control: DropdownButton<AppFontChoice>(
                          value: appState.fontChoice,
                          underline: const SizedBox.shrink(),
                          borderRadius: BorderRadius.circular(7),
                          items: [
                            for (final choice in AppFontChoice.values)
                              DropdownMenuItem(
                                value: choice,
                                child: Text(
                                  _fontLabel(l10n, choice),
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                          ],
                          onChanged: (choice) {
                            if (choice != null) _selectFont(choice);
                          },
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.themeTitle,
                        description: l10n.themeDesc,
                        control: SegmentedButton<ThemeMode>(
                          showSelectedIcon: false,
                          style: ButtonStyle(
                            visualDensity: VisualDensity.compact,
                            textStyle: WidgetStateProperty.all(
                              const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          segments: [
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text(l10n.themeLight),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text(l10n.themeDark),
                            ),
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text(l10n.themeSystem),
                            ),
                          ],
                          selected: {appState.currentThemeMode},
                          onSelectionChanged: (selection) =>
                              appState.updateThemeMode(selection.first),
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.accentTitle,
                        description: l10n.accentDesc,
                        control: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final choice in AppAccentChoice.values)
                              Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: _AccentSwatch(
                                  color: choice.swatch,
                                  selected: appState.accentChoice == choice,
                                  tooltip: _accentLabel(l10n, choice),
                                  onTap: () =>
                                      appState.updateAccentChoice(choice),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                if (_section == _SettingsSection.dataset)
                  _SettingsCard(
                    children: [
                      _SettingsRow(
                        title: l10n.captionTypesTitle,
                        description: l10n.captionTypesDesc,
                        control: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: () => showCaptionTypesDialog(context),
                          icon: const Icon(Icons.notes_outlined, size: 15),
                          label: Text(l10n.llmManageAction),
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.includeSubdirsTitle,
                        description: l10n.includeSubdirsDesc,
                        control: AppSwitch(
                          value: appState.includeSubdirectories,
                          onChanged: appState.updateIncludeSubdirectories,
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.autoSaveTitle,
                        description: l10n.autoSaveDesc,
                        control: AppSwitch(
                          value: appState.autoSave,
                          onChanged: appState.updateAutoSave,
                        ),
                      ),
                      // The dictionary notifies far too often to be forwarded
                      // through AppState (every 256 KB of a download), so
                      // these two rows subscribe to it directly.
                      _SettingsRow(
                        title: l10n.tagDictionaryTitle,
                        description: l10n.tagDictionaryDesc,
                        control: ListenableBuilder(
                          listenable: appState.tagDictionary,
                          builder: (context, _) => Text(
                            _tagDictionaryStatus(l10n, appState.tagDictionary),
                            style: monoStyle(context, size: 12.5),
                          ),
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.tagDictionaryFullTitle,
                        description: l10n.tagDictionaryFullDesc,
                        control: ListenableBuilder(
                          listenable: appState.tagDictionary,
                          builder: (context, _) => _TagDictionaryAction(
                            dictionary: appState.tagDictionary,
                            onDownload: _downloadFullTagDictionary,
                            l10n: l10n,
                          ),
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.tagGlossTitle,
                        description: l10n.tagGlossDesc,
                        control: DropdownButton<TagGlossDisplay>(
                          value: appState.tagGlossDisplay,
                          underline: const SizedBox.shrink(),
                          borderRadius: BorderRadius.circular(7),
                          items: [
                            for (final mode in TagGlossDisplay.values)
                              DropdownMenuItem(
                                value: mode,
                                child: Text(
                                  _glossModeLabel(l10n, mode),
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                          ],
                          onChanged: (mode) => mode == null
                              ? null
                              : appState.updateTagGlossDisplay(mode),
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.tagDictionaryManageTitle,
                        description: l10n.tagDictionaryManageDesc,
                        control: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          // A jump, not a nested modal: the dictionary is a
                          // window of its own — wide, and worth keeping open
                          // beside the editor — so settings steps out of the
                          // way instead of stacking a second dialog on top of
                          // itself.
                          onPressed: () {
                            final navigator = Navigator.of(context);
                            navigator.pop();
                            showTagDictionaryDialog(navigator.context);
                          },
                          icon: const Icon(Icons.translate, size: 15),
                          label: Text(l10n.tagDictionaryOpenAction),
                        ),
                      ),
                    ],
                  ),
                if (_section == _SettingsSection.shortcuts) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10, left: 2),
                    child: Text(
                      l10n.shortcutsDesc,
                      style: TextStyle(fontSize: 12, color: semantic.muted),
                    ),
                  ),
                  _SettingsCard(
                    children: [
                      for (final entry in _shortcutEntries(l10n))
                        _ShortcutRow(label: entry.$1, keys: entry.$2),
                    ],
                  ),
                ],
                if (_section == _SettingsSection.assistant) ...[
                  _SettingsCard(
                    children: [
                      _SettingsRow(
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
                                  for (final LlmProviderProfile p
                                      in appState.llmProfiles)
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
                      _SettingsRow(
                        title: l10n.agentConfirmWritesTitle,
                        description: l10n.agentConfirmWritesDesc,
                        control: AppSwitch(
                          value: appState.agentConfirmWrites,
                          onChanged: appState.updateAgentConfirmWrites,
                        ),
                      ),
                      _SettingsRow(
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
                      _SettingsRow(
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
                      _SettingsRow(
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
                      style: TextStyle(fontSize: 12, color: semantic.muted),
                    ),
                  ),
                  _SettingsCard(
                    title: l10n.agentToolPacksTitle,
                    children: [
                      for (final pack in AgentToolPack.values)
                        _SettingsRow(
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
                if (_section == _SettingsSection.data)
                  _SettingsCard(
                    children: [
                      _SettingsRow(
                        title: l10n.dataExportTitle,
                        description: l10n.dataExportDesc,
                        control: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: () => showDataExportDialog(context),
                          icon: const Icon(Icons.save_alt, size: 15),
                          label: Text(l10n.dataExportAction),
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.dataImportTitle,
                        description: l10n.dataImportDesc,
                        control: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: () => showDataImportDialog(context),
                          icon: const Icon(Icons.file_open_outlined, size: 15),
                          label: Text(l10n.dataImportAction),
                        ),
                      ),
                    ],
                  ),
                if (_section == _SettingsSection.about)
                  _SettingsCard(
                    title: l10n.aboutSection,
                    children: [
                      _SettingsRow(
                        title: l10n.versionTitle,
                        description: l10n.versionDesc,
                        control: Text(
                          AppInfo.version,
                          style: monoStyle(context, size: 12.5),
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.licenseTitle,
                        description: AppInfo.copyright,
                        control: Text(
                          AppInfo.license,
                          style: monoStyle(context, size: 12.5),
                        ),
                      ),
                      _SettingsRow(
                        title: l10n.sourceCodeTitle,
                        description: AppInfo.repositoryUrl,
                        control: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: _openRepository,
                          icon: const Icon(Icons.open_in_new, size: 15),
                          label: const Text('GitHub'),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 18),
                if (_section == _SettingsSection.about)
                  _SettingsCard(
                    title: l10n.dangerZone,
                    danger: true,
                    children: [
                      _SettingsRow(
                        title: l10n.resetSettings,
                        description: l10n.resetDesc,
                        control: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.error,
                            side: BorderSide(
                              color: Theme.of(
                                context,
                              ).colorScheme.error.withAlpha(150),
                            ),
                            visualDensity: VisualDensity.compact,
                            textStyle: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: _showResetConfirmationDialog,
                          child: Text(l10n.resetAction),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// (label, key combo) pairs for the shortcuts help list, in the same order
/// they're bound in [WorkbenchView].
List<(String, String)> _shortcutEntries(AppLocalizations l10n) {
  final mod = primaryModifierLabel;
  return [
    (l10n.save, '$mod+S'),
    (l10n.shortcutFilterLabel, '$mod+F'),
    (l10n.shortcutAiTagLabel, '$mod+E'),
    (l10n.dictManagerTitle, '$mod+D'),
    (l10n.agentPanelTitle, '$mod+I'),
    (l10n.undo, '$mod+Z'),
    (l10n.redo, '$mod+Shift+Z / $mod+Y'),
    (l10n.shortcutNavigateImagesLabel, '← / →'),
    (l10n.shortcutMoveAnchorLabel, '[ / ]'),
  ];
}

String _glossModeLabel(AppLocalizations l10n, TagGlossDisplay mode) =>
    switch (mode) {
      TagGlossDisplay.off => l10n.tagGlossModeOff,
      TagGlossDisplay.inline => l10n.tagGlossModeInline,
      TagGlossDisplay.tooltip => l10n.tagGlossModeTooltip,
    };

String _tagDictionaryStatus(
  AppLocalizations l10n,
  TagDictionaryService dictionary,
) {
  if (!dictionary.isReady) return l10n.tagDictionaryStatusLoading;
  return dictionary.source == TagDictionarySource.full
      ? l10n.tagDictionaryStatusFull(dictionary.entryCount)
      : l10n.tagDictionaryStatusBundled(dictionary.entryCount);
}

/// Download / remove control for the optional full dictionary, with the
/// download's own progress in place of the button while it runs.
class _TagDictionaryAction extends StatelessWidget {
  const _TagDictionaryAction({
    required this.dictionary,
    required this.onDownload,
    required this.l10n,
  });

  final TagDictionaryService dictionary;
  final Future<void> Function() onDownload;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    if (dictionary.busy) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 13,
            height: 13,
            // Indeterminate until the server sends a content length.
            child: CircularProgressIndicator(
              strokeWidth: 1.5,
              value: dictionary.progress,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            l10n.tagDictionaryDownloading,
            style: TextStyle(fontSize: 12.5, color: context.semantic.muted),
          ),
        ],
      );
    }

    final installed = dictionary.hasFullDictionary;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      onPressed: installed ? dictionary.removeFullDictionary : onDownload,
      icon: Icon(installed ? Icons.delete_outline : Icons.download, size: 15),
      label: Text(
        installed
            ? l10n.tagDictionaryRemoveAction
            : l10n.tagDictionaryDownloadAction,
      ),
    );
  }
}

/// Which group of settings the dialog is showing.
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

enum _SettingsSection { appearance, dataset, shortcuts, assistant, data, about }

/// macOS-style source list: one entry per group, version pinned to the foot.
class _SettingsSidebar extends StatelessWidget {
  const _SettingsSidebar({required this.section, required this.onSelect});

  final _SettingsSection section;
  final ValueChanged<_SettingsSection> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;

    final entries = <(_SettingsSection, IconData, String)>[
      (
        _SettingsSection.appearance,
        Icons.palette_outlined,
        l10n.appearanceSection,
      ),
      (_SettingsSection.dataset, Icons.dataset_outlined, l10n.datasetSection),
      (
        _SettingsSection.shortcuts,
        Icons.keyboard_outlined,
        l10n.shortcutsSection,
      ),
      (_SettingsSection.assistant, Icons.smart_toy_outlined, l10n.llmSection),
      (_SettingsSection.data, Icons.import_export, l10n.dataSection),
      (_SettingsSection.about, Icons.info_outline, l10n.aboutSection),
    ];

    return SizedBox(
      width: 180,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          for (final (value, icon, label) in entries)
            _SidebarEntry(
              icon: icon,
              label: label,
              selected: section == value,
              onTap: () => onSelect(value),
            ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text(
              AppInfo.version,
              style: monoStyle(
                context,
                size: AppText.small,
                color: semantic.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarEntry extends StatelessWidget {
  const _SidebarEntry({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final semantic = context.semantic;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 1, 8, 1),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.22)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected ? scheme.primary : semantic.muted,
                ),
                const SizedBox(width: 9),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppText.base,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? scheme.onSurface : semantic.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 模态下载进度对话框：打开即开始下载，成功 pop(true)，失败提示后 pop(false)。
class _FontDownloadDialog extends StatefulWidget {
  const _FontDownloadDialog({required this.choice, required this.title});

  final AppFontChoice choice;
  final String title;

  @override
  State<_FontDownloadDialog> createState() => _FontDownloadDialogState();
}

class _FontDownloadDialogState extends State<_FontDownloadDialog> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final fonts = context.read<AppState>().fontService;
    try {
      await fonts.downloadAndLoad(widget.choice);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.fontDownloadFailed('$e'))));
      Navigator.of(context).pop(false);
    }
  }

  String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final fonts = context.read<AppState>().fontService;
    final semantic = context.semantic;
    return AlertDialog(
      title: Text(widget.title),
      content: ListenableBuilder(
        listenable: fonts,
        builder: (context, _) {
          final received = fonts.receivedBytes;
          final total = fonts.totalBytes;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 首个进度包到达前显示不定长进度条。
              LinearProgressIndicator(value: fonts.progress),
              const SizedBox(height: 10),
              Text(
                total > 0
                    ? '${_mb(received)} MB / ${_mb(total)} MB'
                    : '${_mb(received)} MB',
                style: monoStyle(context, size: 12, color: semantic.muted),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// A single tappable accent color dot. The selected one carries a ring in
/// the surrounding line color plus a check mark for a non-color cue.
class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.color,
    required this.selected,
    required this.tooltip,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    // A check that stays legible on any swatch hue.
    final checkColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? onSurface : semantic.line,
              width: selected ? 2 : 1,
            ),
          ),
          child: selected
              ? Icon(Icons.check, size: 15, color: checkColor)
              : null,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    this.title,
    required this.children,
    this.danger = false,
  });

  /// Null when the sidebar entry already names this group — a card headed
  /// "Appearance" under a sidebar row reading "Appearance" is just an echo.
  final String? title;
  final List<Widget> children;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final borderColor = danger
        ? Color.alphaBlend(scheme.error.withAlpha(115), semantic.line)
        : semantic.line;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: semantic.raised,
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: semantic.line)),
              ),
              child: Text(
                title!,
                style: TextStyle(
                  fontSize: AppText.secondary,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: danger ? scheme.error : semantic.muted,
                ),
              ),
            ),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    required this.description,
    required this.control,
  });

  final String title;
  final String description;
  final Widget control;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(fontSize: 12, color: semantic.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          control,
        ],
      ),
    );
  }
}

/// One line of the shortcuts help list: an action label and its key combo,
/// the latter rendered as a keycap-style chip.
class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.label, required this.keys});

  final String label;
  final String keys;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13.5))),
          const SizedBox(width: 18),
          _ShortcutKeycap(keys),
        ],
      ),
    );
  }
}

class _ShortcutKeycap extends StatelessWidget {
  const _ShortcutKeycap(this.keys);

  final String keys;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: semantic.raised,
        border: Border.all(color: semantic.line),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(keys, style: monoStyle(context, size: 12.5)),
    );
  }
}
