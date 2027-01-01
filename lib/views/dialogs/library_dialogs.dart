import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/tag_group.dart';
import '../../services/json_file_dialogs.dart';
import '../../state/app_state.dart';
import '../../widgets/panel_widgets.dart';
import 'tag_group_dialog.dart';

/// Library and group dialogs operate on the current provider. Organize-mode
/// selection stays with the caller, which is notified only after clearing.
class LibraryDialogs {
  const LibraryDialogs(this.context, {required this.onCleared});
  final BuildContext context;
  final VoidCallback onCleared;

  Future<void> showAddDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    final tags = await _promptForTags(
      title: l10n.addTagsTitle,
      hint: l10n.addTagsContent,
    );
    if (tags != null && tags.isNotEmpty) {
      await appState.addCommonTags(tags);
    }
  }

  Future<void> _showImportDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    final tags = await _promptForTags(
      title: l10n.importTagsTitle,
      hint: l10n.importTagsContent,
    );
    if (tags != null) {
      await appState.updateCommonTags(tags);
    }
  }

  Future<List<String>?> _promptForTags({
    required String title,
    required String hint,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    var draft = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 380,
          child: TextField(
            onChanged: (value) => draft = value,
            decoration: InputDecoration(hintText: hint),
            maxLines: 4,
            autofocus: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true) return null;
    return draft
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// Section-header context menu: edit (name/color) or delete the group.
  Future<void> showGroupMenu(Offset position, TagGroup group) async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final action = await showPanelContextMenu<String>(
      context: context,
      position: position,
      items: [
        panelMenuItem(
          context: context,
          value: 'edit',
          icon: Icons.edit_outlined,
          label: l10n.editGroupMenu,
        ),
        panelMenuItem(
          context: context,
          value: 'delete',
          icon: Icons.delete_outline,
          label: l10n.deleteGroupMenu,
          color: scheme.error,
        ),
      ],
    );
    if (action == null || !context.mounted) return;

    if (action == 'edit') {
      final input = await showTagGroupDialog(context, existing: group);
      if (input == null) return;
      await appState.updateTagGroup(
        group.id,
        name: input.name,
        color: input.color,
      );
    } else if (action == 'delete') {
      await confirmDeleteGroup(group);
    }
  }

  /// Quick color change from the organize-mode dot: preset swatches in a
  /// popup, with the full edit dialog behind a "custom" entry.
  Future<void> showColorSwatches(Offset position, TagGroup group) async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    final scheme = Theme.of(context).colorScheme;
    const custom = -1;
    final picked = await showPanelContextMenu<int>(
      context: context,
      position: position,
      items: [
        PopupMenuItem<int>(
          enabled: false,
          height: 36,
          child: SizedBox(
            width: 168,
            child: Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final preset in kTagGroupPresetColors)
                  InkWell(
                    // Pops the menu route with the swatch as its result.
                    onTap: () => Navigator.of(context).pop(preset),
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(preset),
                        border: Border.all(
                          color: group.color == preset
                              ? scheme.primary
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: group.color == preset
                          ? const Icon(Icons.check, size: 13)
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const PopupMenuDivider(height: 10),
        panelMenuItem(
          context: context,
          value: custom,
          icon: Icons.palette_outlined,
          label: l10n.customColorLabel,
        ),
      ],
    );
    if (picked == null || !context.mounted) return;

    if (picked == custom) {
      final input = await showTagGroupDialog(context, existing: group);
      if (input == null) return;
      await appState.updateTagGroup(
        group.id,
        name: input.name,
        color: input.color,
      );
    } else {
      await appState.updateTagGroup(group.id, color: picked);
    }
  }

  /// Confirm-and-delete for a group; its tags return to ungrouped.
  Future<void> confirmDeleteGroup(TagGroup group) async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    final confirmed = await confirm(
      title: l10n.deleteGroupMenu,
      message: l10n.deleteGroupConfirmContent(group.name),
    );
    if (confirmed) await appState.deleteTagGroup(group.id);
  }

  Future<bool> confirm({required String title, required String message}) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  void snack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Overflow menu on the panel header: paste import/replace, file
  /// import/export, and clearing the library.
  Future<void> showMoreMenu(BuildContext buttonContext) async {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final box = buttonContext.findRenderObject()! as RenderBox;
    final action = await showPanelContextMenu<String>(
      context: context,
      position: box.localToGlobal(Offset(0, box.size.height)),
      items: [
        panelMenuItem(
          context: context,
          value: 'paste',
          icon: Icons.swap_horiz,
          label: l10n.importTagsTitle,
        ),
        panelMenuItem(
          context: context,
          value: 'importFile',
          icon: Icons.file_open_outlined,
          label: l10n.importFromFile,
        ),
        panelMenuItem(
          context: context,
          value: 'exportAll',
          icon: Icons.save_alt,
          label: l10n.exportLibraryMenu,
        ),
        panelMenuItem(
          context: context,
          value: 'exportGroups',
          icon: Icons.save_alt,
          label: l10n.exportGroupsMenu,
        ),
        const PopupMenuDivider(height: 10),
        panelMenuItem(
          context: context,
          value: 'clear',
          icon: Icons.delete_sweep_outlined,
          label: l10n.clearLibrary,
          color: scheme.error,
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    switch (action) {
      case 'paste':
        await _showImportDialog();
      case 'importFile':
        await _importFromFile();
      case 'exportAll':
        await _exportLibrary(groupsOnly: false);
      case 'exportGroups':
        await _exportLibrary(groupsOnly: true);
      case 'clear':
        await _confirmClearLibrary();
    }
  }

  Future<void> _importFromFile() async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    try {
      final text = await pickAndReadJson();
      if (text == null) return;
      final imported = await appState.importLibraryJson(text);
      if (!context.mounted) return;
      snack(l10n.importSummary(imported.tagsAdded, imported.groupsCreated));
    } on FormatException catch (e) {
      if (context.mounted) snack(l10n.importFailedMsg(e.message));
    } on FileSystemException catch (e) {
      if (context.mounted) snack(l10n.importFailedMsg(e.message));
    }
  }

  Future<void> _exportLibrary({required bool groupsOnly}) async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    try {
      final path = await saveJson(
        fileName: groupsOnly ? 'tag_groups.json' : 'tag_library.json',
        contents: appState.exportLibraryJson(groupsOnly: groupsOnly),
      );
      if (path == null || !context.mounted) return;
      snack(l10n.exportedTo(path));
    } on FileSystemException catch (e) {
      if (context.mounted) snack(l10n.exportFailedMsg(e.message));
    }
  }

  Future<void> _confirmClearLibrary() async {
    final l10n = AppLocalizations.of(context)!;
    final appState = context.read<AppState>();
    final count = appState.commonTags.length;
    if (count == 0) return;
    if (await confirm(
      title: l10n.clearLibrary,
      message: l10n.clearLibraryConfirmContent(count),
    )) {
      await appState.clearCommonTags();
      if (context.mounted) onCleared();
    }
  }

  Future<void> createGroup() async {
    final appState = context.read<AppState>();
    final input = await showTagGroupDialog(context);
    if (input != null) {
      await appState.createTagGroup(input.name, input.color);
    }
  }
}
