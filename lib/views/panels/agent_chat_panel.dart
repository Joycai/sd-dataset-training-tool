import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/prompt_preset.dart';
import '../../state/agent_chat_state.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../dialogs/character_sheet_dialog.dart';
import '../dialogs/settings_dialog.dart';
import 'agent_chat_cards.dart';
import 'agent_chat_composer.dart';
import 'image_operation_review.dart';

export 'agent_panel_header.dart' show AgentPanelHeader;

/// The AI assistant's body: transcript, run state, and input row.
///
/// The header and the surface around it belong to whatever hosts this — the
/// floating dock draws its own glass frame and title bar so the panel can be
/// dragged and collapsed without this widget knowing about either.
class AgentChatPanel extends StatefulWidget {
  const AgentChatPanel({super.key});

  @override
  State<AgentChatPanel> createState() => _AgentChatPanelState();
}

class _AgentChatPanelState extends State<AgentChatPanel> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final FocusNode _inputFocus = FocusNode();
  int _lastRevision = -1;

  /// How far above the bottom still counts as "at the bottom" for the
  /// auto-scroll — roughly one bubble of slack.
  static const double _autoScrollSlack = 48;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _send(AgentChatState chat) {
    final text = _input.text.trim();
    if (text.isEmpty || chat.busy || !chat.hasProfile) return;
    _input.clear();
    chat.send(text);
    _inputFocus.requestFocus();
  }

  /// Large modal editor for longer prompts; shares the input controller so
  /// text survives opening/closing either way.
  Future<void> _openComposer() async {
    final chat = context.read<AgentChatState>();
    final l10n = AppLocalizations.of(context)!;
    final send = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.agentComposerTitle),
        content: SizedBox(
          width: 560,
          height: 340,
          child: TextField(
            controller: _input,
            autofocus: true,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            keyboardType: TextInputType.multiline,
            style: const TextStyle(fontSize: 13, height: 1.5),
            decoration: InputDecoration(
              hintText: l10n.agentInputHint,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            child: Text(l10n.cancel),
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          FilledButton(
            child: Text(l10n.agentSend),
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    if (send == true && mounted) _send(chat);
  }

  /// Drops a preset's text into the input rather than sending it: presets are
  /// starting points, and the user usually has a detail to add before the
  /// assistant runs off and edits captions.
  void _insertPreset(PromptPreset preset) {
    final text = preset.content.trim();
    if (text.isEmpty) return;
    final current = _input.text.trimRight();
    final next = current.isEmpty ? text : '$current\n$text';
    _input.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    _inputFocus.requestFocus();
  }

  /// The character-sheet skill: collect the sheet, then hand the compiled
  /// task straight to the session. Unlike a preset this does not stop in the
  /// input box — the dialog's start button is the confirmation.
  Future<void> _startCharacterSheet() async {
    final chat = context.read<AgentChatState>();
    final l10n = AppLocalizations.of(context)!;
    final input = await showCharacterSheetDialog(context);
    if (input == null || !mounted) return;
    if (chat.busy || !chat.hasProfile) return;
    unawaited(
      chat.startCharacterSheet(
        input,
        summary: characterSheetSummary(l10n, input),
      ),
    );
  }

  void _autoScroll(AgentChatState chat) {
    if (chat.revision == _lastRevision) return;
    _lastRevision = chat.revision;
    // Follow the stream only while the user is already at the bottom:
    // yanking the viewport down while they are scrolled up reading earlier
    // output loses their place (and forces a tail relayout for nothing).
    if (_scroll.hasClients &&
        _scroll.position.pixels <
            _scroll.position.maxScrollExtent - _autoScrollSlack) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final chat = context.watch<AgentChatState>();
    // Settings can add the first backend or remove the last one without
    // changing the conversation.
    final hasProfile = context.select(
      (AppState app) => app.activeLlmProfile != null,
    );
    _autoScroll(chat);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: hasProfile || chat.entries.isNotEmpty
              // markdown_widget still builds on the SDK's
              // package:flutter/material.dart: its SelectionArea asks for the
              // legacy MaterialLocalizations and its list bullets read the
              // legacy Theme. The bridge republishes this app's theme and
              // Material strings as those legacy ones, so the markdown follows
              // the app instead of falling back to light English defaults. It
              // is deprecated only as a migration aid, to be dropped once the
              // package moves to material_ui.
              //
              // Once around the whole transcript, not per bubble: the bridge
              // rebuilds a full legacy ThemeData every build, and this panel
              // rebuilds on every streaming delta.
              // ignore: deprecated_member_use
              ? MaterialUiCompatibilityBridge(
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                    itemCount: chat.entries.length,
                    itemBuilder: (context, index) => AgentEntryRow(
                      entry: chat.entries[index],
                      // The bubble still growing renders as plain text: parsing
                      // the accumulated markdown on every delta is O(len²) over
                      // one reply. It becomes markdown on the next rebuild
                      // after its last delta (a tool call or the run's end).
                      streaming: chat.busy && index == chat.entries.length - 1,
                      // Only the failure at the end of the transcript can be
                      // retried: anything above it has been overtaken by
                      // whatever the conversation did next.
                      onRetry: index == chat.entries.length - 1 && chat.canRetry
                          ? chat.retry
                          : null,
                    ),
                  ),
                )
              : _NoProfileHint(),
        ),
        if (chat.busy)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.6,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.agentRunning,
                  style: TextStyle(fontSize: 11.5, color: semantic.muted),
                ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: scheme.error,
                    textStyle: const TextStyle(fontSize: 11.5),
                  ),
                  onPressed: chat.stopRun,
                  icon: const Icon(Icons.stop_circle_outlined, size: 14),
                  label: Text(l10n.agentStop),
                ),
              ],
            ),
          ),
        if (chat.pendingQuestion != null) AgentQuestionCard(chat: chat),
        if (chat.pendingContinue != null) AgentContinueCard(chat: chat),
        if (chat.imageOperations case final operations?)
          TextButton.icon(
            onPressed: chat.busy || operations.busy
                ? null
                : () => showImageProcessingDialog(context, operations),
            icon: const Icon(Icons.crop, size: 16),
            label: Text(l10n.imageProcessingTitle),
          ),
        if (chat.pendingConfirm != null) AgentConfirmBar(chat: chat),
        AgentInputRow(
          controller: _input,
          focusNode: _inputFocus,
          enabled: hasProfile && !chat.busy,
          onSend: () => _send(chat),
          onExpand: _openComposer,
          onPickPreset: _insertPreset,
          onStartSkill: _startCharacterSheet,
        ),
        AgentInputFooter(chat: chat),
      ],
    );
  }
}

class _NoProfileHint extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    // Scrollable: as a floating panel this can be shorter than the hint,
    // and a clipped call-to-action is worse than a scrolled one.
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.smart_toy_outlined, size: 28, color: semantic.muted),
            const SizedBox(height: 10),
            Text(
              l10n.agentNoProfileHint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: semantic.muted),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(fontSize: 12),
              ),
              onPressed: () => showSettingsDialog(context),
              child: Text(l10n.agentOpenSettings),
            ),
          ],
        ),
      ),
    );
  }
}
