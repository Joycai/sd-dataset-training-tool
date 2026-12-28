import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../agent/agent_session.dart';
import '../../l10n/app_localizations.dart';
import '../../models/prompt_preset.dart';
import '../../state/agent_chat_state.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../dialogs/prompt_preset_dialog.dart';
import 'agent_panel_header.dart';

/// Multi-line input: grows up to 5 lines, Enter sends, Shift+Enter inserts a
/// newline, and the expand button opens the large composer dialog.
///
/// The field and its three actions sit inside one rounded slot so the whole
/// composer reads as a single control, the way the transcript above it reads
/// as a stack of cards.
class AgentInputRow extends StatelessWidget {
  const AgentInputRow({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onSend,
    required this.onExpand,
    required this.onPickPreset,
    required this.onStartSkill,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final VoidCallback onSend;
  final VoidCallback onExpand;
  final ValueChanged<PromptPreset> onPickPreset;
  final VoidCallback onStartSkill;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: semantic.line)),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: semantic.line),
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              // Plain Enter sends; Shift+Enter falls through to the text
              // field's default newline insertion.
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.enter): onSend,
                  const SingleActivator(LogicalKeyboardKey.numpadEnter): onSend,
                },
                child: Padding(
                  // Bottom-aligned against 30px action slots, the field's own
                  // baseline would otherwise sit a few pixels too low.
                  padding: const EdgeInsets.only(bottom: 6),
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    enabled: enabled,
                    style: const TextStyle(fontSize: 12.5, height: 1.4),
                    decoration: InputDecoration(
                      hintText: l10n.agentInputHint,
                      hintStyle: TextStyle(fontSize: 12, color: semantic.muted),
                      // Unbounded, the placeholder wraps to four lines in a
                      // narrow panel and the empty composer opens that tall.
                      hintMaxLines: 1,
                      isDense: true,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                    ),
                    minLines: 1,
                    maxLines: 5,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            _PresetMenuButton(
              enabled: enabled,
              onPick: onPickPreset,
              onStartSkill: onStartSkill,
            ),
            const SizedBox(width: 6),
            AgentChromeButton(
              icon: Icons.open_in_full,
              tooltip: l10n.agentExpandInput,
              onPressed: enabled ? onExpand : null,
            ),
            const SizedBox(width: 6),
            AgentChromeButton(
              icon: Icons.send,
              tooltip: l10n.agentSend,
              fill: AgentChromeFill.solid,
              onPressed: enabled ? onSend : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Footer under the composer: cumulative usage on the left, the send/newline
/// reminder on the right.
///
/// With a cap set the counter reads "used / cap" and turns amber near the
/// end, next to a bar of the same ratio: hitting the cap ends the run, and a
/// counter that only ever climbs gives no warning that it is coming.
class AgentInputFooter extends StatelessWidget {
  const AgentInputFooter({super.key, required this.chat});

  final AgentChatState chat;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final cap = chat.tokenCap;
    final used = chat.totalTokens;
    final nearCap = cap > 0 && used >= cap * 0.8;
    final cost = chat.estimatedCost;

    final hint = Text(
      l10n.agentKeyHint,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: AppText.micro, color: semantic.muted),
    );

    // The dock parks its resize grip in this corner, so the row stops short
    // of the panel's right edge.
    const padding = EdgeInsets.fromLTRB(12, 0, 20, 7);

    // Nothing counted yet: the whole footer is the keyboard hint, which is
    // exactly when a first-time user is looking for it.
    if (used == 0) {
      return Padding(
        padding: padding,
        child: Align(alignment: Alignment.centerRight, child: hint),
      );
    }

    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            Flexible(
              child: Text(
                (cap > 0
                        ? l10n.agentTokensUsedOfCap(used, cap)
                        : l10n.agentTokensUsed(used)) +
                    // The currency is whichever one the user typed the
                    // per-Mtoken rates in, so no symbol is attached.
                    (cost == null
                        ? ''
                        : ' · ≈${cost < 0.01 ? cost.toStringAsFixed(4) : cost.toStringAsFixed(2)}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: monoStyle(
                  context,
                  size: 10.5,
                  color: nearCap ? semantic.warn : semantic.muted,
                ),
              ),
            ),
            if (cap > 0) ...[
              const SizedBox(width: 8),
              SizedBox(
                width: 72,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: LinearProgressIndicator(
                    value: (used / cap).clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor: semantic.line,
                    color: nearCap ? semantic.warn : scheme.primary,
                  ),
                ),
              ),
            ],
            // Beside a live counter the hint is the first thing to go: at
            // the panel's usual width there is only room for one of them,
            // and half a keyboard hint teaches nothing.
            if (constraints.maxWidth >= 460) ...[
              const SizedBox(width: 12),
              Flexible(child: hint),
            ],
          ],
        ),
      ),
    );
  }
}

/// The prompts shipped with the app: ready-made starting points for the
/// Anima caption workflows. Built from l10n on each open so they follow
/// the UI language; the ids are stable but never persisted — picking one
/// only fills the input, exactly like a saved preset.
List<PromptPreset> _builtinPromptPresets(AppLocalizations l10n) => [
  PromptPreset(
    id: 'builtin-anima-tag',
    title: l10n.animaTagPresetTitle,
    content: l10n.animaTagPresetBody,
  ),
  PromptPreset(
    id: 'builtin-wd14-from-anima-tag',
    title: l10n.wd14FromAnimaTagPresetTitle,
    content: l10n.wd14FromAnimaTagPresetBody,
  ),
  PromptPreset(
    id: 'builtin-anima-json-generate',
    title: l10n.animaJsonGeneratePresetTitle,
    content: l10n.animaJsonGeneratePresetBody,
  ),
  PromptPreset(
    id: 'builtin-anima-json-reorder',
    title: l10n.animaJsonReorderPresetTitle,
    content: l10n.animaJsonReorderPresetBody,
  ),
];

/// Picker next to the input: the built-in skills, the built-in prompts, the
/// saved prompts, and a way to manage the latter. A preset only fills the
/// input; a skill opens its own dialog and starts from there.
class _PresetMenuButton extends StatelessWidget {
  const _PresetMenuButton({
    required this.enabled,
    required this.onPick,
    required this.onStartSkill,
  });

  /// Mirrors the input field: presets cannot be inserted into a disabled
  /// field, but the manage entry stays reachable either way.
  final bool enabled;

  final ValueChanged<PromptPreset> onPick;
  final VoidCallback onStartSkill;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final presets = context.watch<AppState>().promptPresets;

    return PopupMenuButton<PromptPreset>(
      tooltip: l10n.promptPresetsTitle,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 220, maxWidth: 320),
      position: PopupMenuPosition.over,
      onSelected: onPick,
      // Matches the input row's other two slots; the tint marks it as the
      // one that brings its own content rather than acting on the field.
      child: AgentChromeSlot(
        icon: Icons.auto_awesome,
        fill: AgentChromeFill.tinted,
        enabled: enabled,
      ),
      itemBuilder: (_) => [
        PopupMenuItem<PromptPreset>(
          enabled: false,
          height: 28,
          child: Text(
            l10n.agentSkillsSection,
            style: TextStyle(fontSize: 10.5, color: semantic.muted),
          ),
        ),
        PopupMenuItem<PromptPreset>(
          enabled: enabled,
          height: 38,
          // Like the manage entry: the menu closes before this runs, so the
          // dialog opens from the panel's context, not the popup route's.
          onTap: onStartSkill,
          child: Row(
            children: [
              Icon(Icons.auto_awesome, size: 13, color: scheme.primary),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  l10n.characterSheetSkill,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<PromptPreset>(
          enabled: false,
          height: 28,
          child: Text(
            l10n.builtinPresetsSection,
            style: TextStyle(fontSize: 10.5, color: semantic.muted),
          ),
        ),
        for (final preset in _builtinPromptPresets(l10n))
          PopupMenuItem<PromptPreset>(
            value: preset,
            enabled: enabled,
            height: 42,
            child: _PresetMenuEntry(preset: preset),
          ),
        const PopupMenuDivider(),
        if (presets.isEmpty)
          PopupMenuItem<PromptPreset>(
            enabled: false,
            height: 34,
            child: Text(
              l10n.promptPresetsEmpty,
              style: TextStyle(fontSize: 11.5, color: semantic.muted),
            ),
          ),
        for (final preset in presets)
          PopupMenuItem<PromptPreset>(
            value: preset,
            enabled: enabled,
            height: 42,
            child: _PresetMenuEntry(preset: preset),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<PromptPreset>(
          height: 34,
          // The menu closes before this runs, so it opens the dialog from
          // the panel's context rather than the popup route's.
          onTap: () => showPromptPresetsDialog(context),
          child: Row(
            children: [
              Icon(Icons.tune, size: 13, color: semantic.muted),
              const SizedBox(width: 7),
              Text(
                l10n.promptPresetsManage,
                style: TextStyle(fontSize: 11.5, color: semantic.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PresetMenuEntry extends StatelessWidget {
  const _PresetMenuEntry({required this.preset});

  final PromptPreset preset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final body = preset.content.trim();
    final title = preset.title.trim().isNotEmpty
        ? preset.title.trim()
        : (body.isEmpty ? l10n.promptPresetUntitled : body.split('\n').first);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
        if (body.isNotEmpty)
          Text(
            body,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: semantic.muted),
          ),
      ],
    );
  }
}

/// Question card for the ask_user tool: the model's question, one button per
/// option, and a free-form reply field.
class AgentQuestionCard extends StatelessWidget {
  const AgentQuestionCard({super.key, required this.chat});

  final AgentChatState chat;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pending = chat.pendingQuestion!;
    return _PromptCard(
      icon: Icons.help_outline,
      title: l10n.agentQuestionTitle,
      body: pending.question,
      dismissTooltip: l10n.agentQuestionDismiss,
      customHint: l10n.agentQuestionCustomHint,
      options: [
        for (final option in pending.options)
          (label: option, onPressed: () => chat.resolveQuestion(option)),
      ],
      onDismiss: () => chat.resolveQuestion(null),
      onCustom: chat.resolveQuestion,
    );
  }
}

/// Continue card: the run has spent its turn budget and asks whether to keep
/// going. A typed reply both continues and steers what comes next.
class AgentContinueCard extends StatelessWidget {
  const AgentContinueCard({super.key, required this.chat});

  final AgentChatState chat;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pending = chat.pendingContinue!;
    return _PromptCard(
      icon: Icons.timer_outlined,
      title: l10n.agentTurnLimitTitle,
      body: l10n.agentTurnLimitBody(pending.turnsUsed),
      dismissTooltip: l10n.agentTurnLimitStop,
      customHint: l10n.agentTurnLimitCustomHint,
      options: [
        (
          label: l10n.agentTurnLimitContinue,
          onPressed: () => chat.resolveContinue(const AgentContinueDecision()),
        ),
        (
          label: l10n.agentTurnLimitStop,
          onPressed: () => chat.resolveContinue(null),
        ),
      ],
      onDismiss: () => chat.resolveContinue(null),
      onCustom: (text) =>
          chat.resolveContinue(AgentContinueDecision(note: text)),
    );
  }
}

/// Shared shell for the interactive cards above the input row: a titled box
/// with option buttons and a free-form reply field.
class _PromptCard extends StatefulWidget {
  const _PromptCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.dismissTooltip,
    required this.customHint,
    required this.options,
    required this.onDismiss,
    required this.onCustom,
  });

  final IconData icon;
  final String title;
  final String body;
  final String dismissTooltip;
  final String customHint;
  final List<({String label, VoidCallback onPressed})> options;
  final VoidCallback onDismiss;
  final ValueChanged<String> onCustom;

  @override
  State<_PromptCard> createState() => _PromptCardState();
}

class _PromptCardState extends State<_PromptCard> {
  final TextEditingController _reply = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  void _sendCustom() {
    final text = _reply.text.trim();
    if (text.isEmpty) return;
    _reply.clear();
    widget.onCustom(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: scheme.primary.withAlpha(18),
        border: Border.all(color: scheme.primary.withAlpha(120)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(widget.icon, size: 14, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 14),
                tooltip: widget.dismissTooltip,
                color: semantic.muted,
                visualDensity: VisualDensity.compact,
                onPressed: widget.onDismiss,
              ),
            ],
          ),
          const SizedBox(height: 4),
          SelectableText(
            widget.body,
            style: const TextStyle(fontSize: 12.5, height: 1.4),
          ),
          if (widget.options.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final option in widget.options)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: option.onPressed,
                    child: Text(option.label),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _reply,
                  style: const TextStyle(fontSize: 12),
                  decoration: InputDecoration(
                    hintText: widget.customHint,
                    hintStyle: TextStyle(fontSize: 11.5, color: semantic.muted),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 7,
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _sendCustom(),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.send, size: 15),
                tooltip: l10n.agentSend,
                color: scheme.primary,
                visualDensity: VisualDensity.compact,
                onPressed: _sendCustom,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
