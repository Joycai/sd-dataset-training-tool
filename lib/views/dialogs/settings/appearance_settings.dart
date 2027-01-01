import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/font_service.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import 'settings_card.dart';

class AppearanceSettings extends StatelessWidget {
  const AppearanceSettings({super.key});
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

  Future<void> _selectFont(BuildContext context, AppFontChoice choice) async {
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
    if (confirmed != true || !context.mounted) return;

    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FontDownloadDialog(
        choice: choice,
        title: l10n.fontDownloadingTitle(_fontLabel(l10n, choice)),
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppState>().updateFontChoice(choice);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.watch<AppState>();
    return SettingsCard(
      children: [
        SettingsRow(
          title: l10n.language,
          description: l10n.languageDesc,
          control: DropdownButton<Locale>(
            value: appState.currentLocale,
            underline: const SizedBox.shrink(),
            borderRadius: BorderRadius.circular(7),
            items: const [
              DropdownMenuItem(
                value: Locale('en'),
                child: Text('English', style: TextStyle(fontSize: 13)),
              ),
              DropdownMenuItem(
                value: Locale('zh'),
                child: Text('中文（简体）', style: TextStyle(fontSize: 13)),
              ),
            ],
            onChanged: (locale) {
              if (locale != null) {
                appState.updateLocale(locale);
              }
            },
          ),
        ),
        SettingsRow(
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
              if (choice != null) _selectFont(context, choice);
            },
          ),
        ),
        SettingsRow(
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
              ButtonSegment(value: ThemeMode.dark, label: Text(l10n.themeDark)),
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
        SettingsRow(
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
                    onTap: () => appState.updateAccentChoice(choice),
                  ),
                ),
            ],
          ),
        ),
      ],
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
