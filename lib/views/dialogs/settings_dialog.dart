import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_info.dart';
import '../../l10n/app_localizations.dart';
import '../../services/external_url_opener.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/platform_shortcuts.dart';
import '../../widgets/panel_widgets.dart';
import 'data_transfer_dialog.dart';
import 'settings/appearance_settings.dart';
import 'settings/assistant_settings.dart';
import 'settings/dataset_settings.dart';
import 'settings/settings_card.dart';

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

  /// 用系统默认浏览器打开项目主页。打不开不致命,行内已显示完整链接可手动复制。
  Future<void> _openRepository() =>
      openExternalUrl(Uri.parse(AppInfo.repositoryUrl));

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
      final reset = await context.read<AppState>().resetSettings();
      if (!reset && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.saveFailed)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;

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
                  const AppearanceSettings(),
                if (_section == _SettingsSection.dataset)
                  const DatasetSettings(),
                if (_section == _SettingsSection.shortcuts) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10, left: 2),
                    child: Text(
                      l10n.shortcutsDesc,
                      style: TextStyle(fontSize: 12, color: semantic.muted),
                    ),
                  ),
                  SettingsCard(
                    children: [
                      for (final entry in _shortcutEntries(l10n))
                        _ShortcutRow(label: entry.$1, keys: entry.$2),
                    ],
                  ),
                ],
                if (_section == _SettingsSection.assistant)
                  const AssistantSettings(),
                if (_section == _SettingsSection.data)
                  SettingsCard(
                    children: [
                      SettingsRow(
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
                      SettingsRow(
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
                  SettingsCard(
                    title: l10n.aboutSection,
                    children: [
                      SettingsRow(
                        title: l10n.versionTitle,
                        description: l10n.versionDesc,
                        control: Text(
                          AppInfo.version,
                          style: monoStyle(context, size: 12.5),
                        ),
                      ),
                      SettingsRow(
                        title: l10n.licenseTitle,
                        description: AppInfo.copyright,
                        control: Text(
                          AppInfo.license,
                          style: monoStyle(context, size: 12.5),
                        ),
                      ),
                      SettingsRow(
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
                  SettingsCard(
                    title: l10n.dangerZone,
                    danger: true,
                    children: [
                      SettingsRow(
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
