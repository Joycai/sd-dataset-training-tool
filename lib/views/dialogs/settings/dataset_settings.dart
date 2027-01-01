import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/tag_translation.dart';
import '../../../services/tag_dictionary_service.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/panel_widgets.dart';
import '../caption_type_dialog.dart';
import '../tag_dictionary_dialog.dart';
import 'settings_card.dart';

class DatasetSettings extends StatelessWidget {
  const DatasetSettings({super.key});
  Future<void> _downloadFullTagDictionary(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<AppState>().tagDictionary.downloadFullDictionary();
    } catch (e) {
      if (!messenger.mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.tagDictionaryDownloadFailed('$e'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.watch<AppState>();
    return SettingsCard(
      children: [
        SettingsRow(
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
        SettingsRow(
          title: l10n.includeSubdirsTitle,
          description: l10n.includeSubdirsDesc,
          control: AppSwitch(
            value: appState.includeSubdirectories,
            onChanged: appState.updateIncludeSubdirectories,
          ),
        ),
        SettingsRow(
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
        SettingsRow(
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
        SettingsRow(
          title: l10n.tagDictionaryFullTitle,
          description: l10n.tagDictionaryFullDesc,
          control: ListenableBuilder(
            listenable: appState.tagDictionary,
            builder: (context, _) => _TagDictionaryAction(
              dictionary: appState.tagDictionary,
              onDownload: () => _downloadFullTagDictionary(context),
              l10n: l10n,
            ),
          ),
        ),
        SettingsRow(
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
            onChanged: (mode) =>
                mode == null ? null : appState.updateTagGlossDisplay(mode),
          ),
        ),
        SettingsRow(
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
    );
  }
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
