import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/llm_models.dart';
import '../../state/agent_chat_state.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../dialogs/llm_profile_dialog.dart';

/// Title bar of the floating assistant: identity on the left, window
/// controls on the right, and the whole strip doubles as the drag handle.
class AgentPanelHeader extends StatelessWidget {
  const AgentPanelHeader({
    super.key,
    required this.chat,
    required this.onClose,
    required this.minimized,
    required this.onToggleMinimized,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  /// Fixed bar height. The dock reads it to size its collapsed state, which
  /// is this bar and nothing else.
  static const double height = 58;

  final AgentChatState chat;
  final VoidCallback onClose;
  final bool minimized;
  final VoidCallback onToggleMinimized;
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.move,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) => onDragUpdate(details.delta),
        onPanEnd: (_) => onDragEnd(),
        // Deliberately no double-tap-to-collapse: a double-tap recognizer
        // here keeps the gesture arena open for its timeout, so every single
        // click on the three buttons in this bar would be delayed by ~300ms.
        // The minimize button is the discoverable path anyway.
        child: Container(
          height: height,
          padding: const EdgeInsets.fromLTRB(12, 0, 10, 0),
          decoration: BoxDecoration(
            border: minimized
                ? null
                : Border(bottom: BorderSide(color: semantic.line)),
          ),
          child: Row(
            children: [
              // The assistant's mark: a tinted tile rather than a bare icon,
              // so the panel reads as its own surface and not as one more
              // toolbar of the workbench behind it.
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: scheme.primary.withAlpha(30),
                  border: Border.all(color: scheme.primary.withAlpha(70)),
                  borderRadius: BorderRadius.circular(AppRadii.control + 2),
                ),
                child: Icon(
                  Icons.auto_awesome,
                  size: 16,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.agentPanelTitle,
                      // Two stacked rows in a fixed bar leave the title no
                      // room to wrap when the panel is dragged narrow.
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: AppText.base,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    _ProfileMenuButton(chat: chat),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              AgentChromeButton(
                icon: Icons.add_comment_outlined,
                tooltip: l10n.agentNewSession,
                onPressed: chat.busy ? null : () => chat.resetSession(),
              ),
              const SizedBox(width: 4),
              AgentChromeButton(
                icon: minimized ? Icons.expand_less : Icons.remove,
                tooltip: minimized ? l10n.agentExpand : l10n.agentMinimize,
                onPressed: onToggleMinimized,
              ),
              const SizedBox(width: 4),
              AgentChromeButton(
                icon: Icons.close,
                tooltip: l10n.cancel,
                onPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paint styles for an [AgentChromeSlot]. Secondary actions use an outline,
/// accented actions use a tint, and the send button uses a solid fill.
enum AgentChromeFill { outlined, tinted, solid }

/// The square slot the panel's chrome is built from — title-bar buttons, the
/// preset picker, the input actions. Visual only: the interactive wrappers
/// ([AgentChromeButton], the preset [PopupMenuButton]) supply the gesture, so a
/// menu button and a plain button can look identical.
class AgentChromeSlot extends StatelessWidget {
  const AgentChromeSlot({
    super.key,
    required this.icon,
    this.fill = AgentChromeFill.outlined,
    this.enabled = true,
  });

  /// One size everywhere: the title bar and the input row are the same
  /// grid, and a slot that shrinks in one of them breaks the alignment.
  static const double size = 30;

  final IconData icon;
  final AgentChromeFill fill;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    final (Color? background, Color? border, Color icons) = switch (fill) {
      AgentChromeFill.outlined => (null, semantic.line, semantic.muted),
      AgentChromeFill.tinted => (
        scheme.primary.withAlpha(enabled ? 30 : 14),
        scheme.primary.withAlpha(enabled ? 70 : 34),
        scheme.primary,
      ),
      AgentChromeFill.solid => (
        enabled ? scheme.primary : scheme.primary.withAlpha(60),
        null,
        scheme.onPrimary,
      ),
    };

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        border: border == null ? null : Border.all(color: border),
        borderRadius: BorderRadius.circular(AppRadii.control + 1),
      ),
      child: Icon(
        icon,
        size: 15,
        // Disabled slots dim their glyph rather than their frame: the frame
        // is what keeps the row's rhythm readable.
        color: enabled ? icons : icons.withAlpha(90),
      ),
    );
  }
}

class AgentChromeButton extends StatelessWidget {
  const AgentChromeButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.fill = AgentChromeFill.outlined,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final AgentChromeFill fill;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppRadii.control + 1),
          child: AgentChromeSlot(icon: icon, fill: fill, enabled: enabled),
        ),
      ),
    );
  }
}

/// The backend name under the panel title, doubling as the switcher.
///
/// It used to be plain text: the only way to move the assistant to another
/// model was the Settings dialog, three clicks away from the conversation
/// the switch is about.
class _ProfileMenuButton extends StatelessWidget {
  const _ProfileMenuButton({required this.chat});

  final AgentChatState chat;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final app = context.watch<AppState>();
    final providers = app.llmProviders;
    final activeId = app.activeLlmProfile?.id;
    // With a single provider its name is already in the closed label, so the
    // header would just repeat it above one short list.
    final groupByProvider = providers.length > 1;

    return PopupMenuButton<String>(
      tooltip: l10n.agentSwitchProfile,
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 200, maxWidth: 340),
      padding: EdgeInsets.zero,
      // A run is bound to the backend it started on; switching underneath it
      // would leave the header disagreeing with what is actually answering.
      enabled: !chat.busy,
      onSelected: chat.switchProfile,
      itemBuilder: (_) => [
        if (providers.isEmpty)
          PopupMenuItem<String>(
            enabled: false,
            height: 34,
            child: Text(
              l10n.llmNoProfiles,
              style: TextStyle(fontSize: 11.5, color: semantic.muted),
            ),
          ),
        for (final provider in providers) ...[
          if (groupByProvider)
            PopupMenuItem<String>(
              enabled: false,
              height: 26,
              child: Text(
                provider.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: semantic.muted),
              ),
            ),
          for (final model in provider.models)
            _profileItem(
              context,
              provider: provider,
              model: model,
              grouped: groupByProvider,
              activeId: activeId,
            ),
        ],
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          height: 34,
          // The menu is gone by the time this runs, so the dialog opens from
          // the panel's context rather than the popup route's.
          onTap: () => showLlmProfilesDialog(context),
          child: Row(
            children: [
              Icon(Icons.tune, size: 13, color: semantic.muted),
              const SizedBox(width: 7),
              Text(
                l10n.llmManageProfiles,
                style: TextStyle(fontSize: 11.5, color: semantic.muted),
              ),
            ],
          ),
        ),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The provider stays plain text and the model gets the chip: the
          // model is what the user actually switches between, and a code
          // name deserves the code face.
          if (chat.providerName != null)
            Flexible(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  '${chat.providerName} ·',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppText.micro,
                    color: semantic.muted,
                  ),
                ),
              ),
            ),
          Flexible(
            flex: 3,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 1, 2, 1),
              decoration: BoxDecoration(
                color: semantic.raised,
                border: Border.all(color: semantic.line),
                borderRadius: BorderRadius.circular(AppRadii.input),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      chat.modelLabel ?? l10n.llmNoProfiles,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: monoStyle(
                        context,
                        size: AppText.micro,
                        color: semantic.muted,
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_drop_down, size: 13, color: semantic.muted),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _profileItem(
    BuildContext context, {
    required LlmProvider provider,
    required LlmModelConfig model,
    required bool grouped,
    required String? activeId,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final profile = provider.resolve(model);
    final active = profile.id == activeId;
    // The provider name is already above the row (or in the closed label);
    // a single model under a single provider is the only case with nothing
    // else to say, and there `profile.name` is just the provider name.
    final label = grouped || provider.models.length > 1
        ? model.label
        : profile.name;
    return PopupMenuItem<String>(
      value: profile.id,
      height: 32,
      child: Padding(
        padding: EdgeInsets.only(left: grouped ? 10 : 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: active ? scheme.primary : null,
                ),
              ),
            ),
            if (profile.supportsVision) ...[
              const SizedBox(width: 6),
              Tooltip(
                message: l10n.llmVisionBadge,
                child: Icon(
                  Icons.image_outlined,
                  size: 13,
                  color: semantic.muted,
                ),
              ),
            ],
            if (active) ...[
              const SizedBox(width: 6),
              Icon(Icons.check, size: 13, color: scheme.primary),
            ],
          ],
        ),
      ),
    );
  }
}
