import 'dart:convert';

import 'package:markdown_widget/markdown_widget.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/merge_rules.dart';
import '../../state/agent_chat_state.dart';
import '../../theme/app_theme.dart';
import 'image_operation_review.dart';

/// The chat bubbles' base text style; the streaming bubble renders with it
/// directly so the switch to markdown at the end doesn't visibly reflow.
const _chatTextStyle = TextStyle(fontSize: 12.5, height: 1.45);

// Built once per brightness: the config depends on nothing else, and a fresh
// copy per bubble per rebuild made every visible message re-parse while text
// streamed in.
MarkdownConfig? _chatConfigLight;
MarkdownConfig? _chatConfigDark;

MarkdownConfig _chatConfig(bool isDark) {
  final cached = isDark ? _chatConfigDark : _chatConfigLight;
  if (cached != null) return cached;
  final base = isDark
      ? MarkdownConfig.darkConfig
      : MarkdownConfig.defaultConfig;
  final config = base.copy(configs: [PConfig(textStyle: _chatTextStyle)]);
  if (isDark) {
    _chatConfigDark = config;
  } else {
    _chatConfigLight = config;
  }
  return config;
}

/// Markdown rendering shared by the user and assistant bubbles: the preset
/// for the current brightness with the chat's compact font size.
Widget _chatMarkdown(BuildContext context, String text) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return MarkdownBlock(
    data: text,
    selectable: true,
    config: _chatConfig(isDark),
  );
}

class AgentEntryRow extends StatelessWidget {
  const AgentEntryRow({
    super.key,
    required this.entry,
    this.streaming = false,
    this.onRetry,
  });

  final AgentChatEntry entry;

  /// True for the transcript's last row while a run is in flight — its text
  /// may still be growing, so the assistant bubble skips markdown.
  final bool streaming;

  /// Non-null on a failed run the user can send again; the error card turns
  /// it into a button.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    switch (entry.kind) {
      case AgentEntryKind.user:
        return Align(
          alignment: Alignment.centerRight,
          // IntrinsicWidth keeps short messages shrink-wrapped: the
          // markdown column would otherwise stretch the bubble full-width.
          child: IntrinsicWidth(
            child: Container(
              margin: const EdgeInsets.only(bottom: 8, left: 30),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.primary.withAlpha(26),
                border: Border.all(color: scheme.primary.withAlpha(70)),
                borderRadius: BorderRadius.circular(AppRadii.card - 2),
              ),
              child: _chatMarkdown(context, entry.text),
            ),
          ),
        );
      case AgentEntryKind.assistant:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8, right: 12),
          child: streaming
              ? Text(entry.text, style: _chatTextStyle)
              : _chatMarkdown(context, entry.text),
        );
      case AgentEntryKind.tool:
        return _ToolCard(entry: entry);
      case AgentEntryKind.reasoning:
        return _ReasoningCard(entry: entry);
      case AgentEntryKind.rules:
        return _RulesCard(rules: entry.rules!);
      case AgentEntryKind.notice:
        // A failure is the one notice the user may have to act on, and its
        // text is whatever the server said — a stack of it, sometimes. It
        // gets a card of its own rather than a centered line of italics.
        if (entry.isError) return _ErrorCard(entry: entry, onRetry: onRetry);
        final text = switch (entry.noticeType) {
          AgentNoticeType.historyOutsideScope => l10n.historyOutsideScope,
          AgentNoticeType.cancelled => l10n.agentStoppedNotice,
          AgentNoticeType.reset => l10n.agentSessionResetNotice,
          AgentNoticeType.retrySettingsChanged =>
            l10n.agentRetrySettingsChangedNotice,
          AgentNoticeType.tokenCap => l10n.agentTokenCapNotice,
          AgentNoticeType.profileSwitched => l10n.agentProfileSwitchedNotice(
            entry.text,
          ),
          AgentNoticeType.turnLimitContinued =>
            l10n.agentTurnLimitContinuedNotice(int.tryParse(entry.text) ?? 0),
          AgentNoticeType.turnLimitStopped => l10n.agentTurnLimitStoppedNotice,
          AgentNoticeType.outputTruncated => l10n.agentOutputTruncatedNotice,
          AgentNoticeType.contextCompacted => l10n.agentContextCompactedNotice(
            int.tryParse(entry.text) ?? 0,
          ),
          AgentNoticeType.contextOverBudget =>
            l10n.agentContextOverBudgetNotice,
          AgentNoticeType.error || null => entry.text,
        };
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontStyle: FontStyle.italic,
              color: semantic.muted,
            ),
          ),
        );
    }
  }
}

/// A run that ended in a failure: what went wrong, and — when sending the
/// same request again could work — the button that does it.
///
/// The retry resumes the conversation rather than restarting it, so a sweep
/// that timed out on its fortieth image does not redo the first thirty-nine.
class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.entry, this.onRetry});

  final AgentChatEntry entry;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 8, right: 12),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: scheme.error.withAlpha(16),
        border: Border.all(color: scheme.error.withAlpha(90)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline, size: 14, color: scheme.error),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.agentErrorTitle,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Selectable: an API error body is something the user pastes into a
          // provider's support form or an issue.
          SelectableText(
            entry.text,
            style: const TextStyle(fontSize: 12, height: 1.4),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(fontSize: 11.5),
                ),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 14),
                label: Text(l10n.agentRetry),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The model's reasoning stream for one turn: a muted, collapsed line the
/// user can expand. It exists so a thinking model streams *something* —
/// minutes of silent "Thinking…" reads as a dead connection — while keeping
/// the reasoning visually subordinate to the answer.
class _ReasoningCard extends StatefulWidget {
  const _ReasoningCard({required this.entry});

  final AgentChatEntry entry;

  @override
  State<_ReasoningCard> createState() => _ReasoningCardState();
}

class _ReasoningCardState extends State<_ReasoningCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final muted = TextStyle(
      fontSize: 11,
      fontStyle: FontStyle.italic,
      color: semantic.muted,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8, right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(AppRadii.control),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.psychology_outlined,
                    size: 13,
                    color: semantic.muted,
                  ),
                  const SizedBox(width: 5),
                  Text(l10n.agentReasoningLabel, style: muted),
                  const SizedBox(width: 3),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    size: 13,
                    color: semantic.muted,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 2),
              child: SelectableText(widget.entry.text, style: muted),
            ),
        ],
      ),
    );
  }
}

/// A one-line tool call that expands to show its arguments and result.
class _ToolCard extends StatefulWidget {
  const _ToolCard({required this.entry});

  final AgentChatEntry entry;

  @override
  State<_ToolCard> createState() => _ToolCardState();
}

class _ToolCardState extends State<_ToolCard> {
  bool _expanded = false;

  static String _clip(String s) =>
      s.length <= 1500 ? s : '${s.substring(0, 1500)}…';

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final entry = widget.entry;

    return Container(
      margin: const EdgeInsets.only(bottom: 8, right: 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: semantic.line),
        borderRadius: BorderRadius.circular(AppRadii.control + 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(AppRadii.control + 2),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  if (entry.running)
                    SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: scheme.primary,
                      ),
                    )
                  else
                    Icon(
                      entry.isError
                          ? Icons.error_outline
                          : Icons.check_circle_outline,
                      size: 14,
                      // A finished call is a small good-news event: the ok
                      // green says so at a glance while scrolling a long run.
                      color: entry.isError ? scheme.error : semantic.ok,
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      entry.toolName,
                      overflow: TextOverflow.ellipsis,
                      style: monoStyle(context, size: 11.5),
                    ),
                  ),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    size: 14,
                    color: semantic.muted,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Container(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (entry.toolArgs.isNotEmpty && entry.toolArgs != '{}')
                    SelectableText(
                      _clip(entry.toolArgs),
                      style: monoStyle(
                        context,
                        size: 10.5,
                        color: semantic.muted,
                      ),
                    ),
                  if (entry.toolResult.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    SelectableText(
                      _clip(entry.toolResult),
                      style: monoStyle(
                        context,
                        size: 10.5,
                        color: entry.isError ? scheme.error : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The merge rules the assistant proposed, laid out for review.
///
/// This is the deliverable of the planning phase, so it renders expanded
/// rather than as another collapsed tool row: the user is meant to read every
/// garment mapping and catch the wrong ones before anything is applied.
class _RulesCard extends StatelessWidget {
  const _RulesCard({required this.rules});

  final CharacterMergeRules rules;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 8, right: 12),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: scheme.primary.withAlpha(14),
        border: Border.all(color: scheme.primary.withAlpha(90)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.rule, size: 14, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  rules.character.isEmpty
                      ? l10n.mergeRulesTitle
                      : '${l10n.mergeRulesTitle} · ${rules.character}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (rules.sampledImages > 0)
                Text(
                  l10n.mergeRulesSampled(rules.sampledImages),
                  style: TextStyle(fontSize: 10.5, color: semantic.muted),
                ),
            ],
          ),
          if (rules.triggerWord.isNotEmpty)
            _section(context, l10n.mergeRulesTrigger, [rules.triggerWord]),
          if (rules.identityTags.isNotEmpty)
            _section(context, l10n.mergeRulesIdentity, rules.identityTags),
          if (rules.conflictTags.isNotEmpty)
            _section(
              context,
              l10n.mergeRulesConflict,
              rules.conflictTags,
              muted: true,
            ),
          if (rules.garments.isNotEmpty) ...[
            _label(context, l10n.mergeRulesGarments),
            for (final g in rules.garments) _garment(context, l10n, g),
          ],
          if (rules.passthrough.isNotEmpty)
            _section(
              context,
              l10n.mergeRulesPassthrough,
              rules.passthrough,
              muted: true,
            ),
          if (rules.notes.isNotEmpty) ...[
            _label(context, l10n.mergeRulesNotes),
            Text(
              rules.notes,
              style: TextStyle(
                fontSize: 11,
                height: 1.45,
                color: semantic.muted,
              ),
            ),
          ],
          // The rules are saved but inert until a batch run applies them, and
          // that lives outside this panel.
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              l10n.mergeRulesApplyHint,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.4,
                color: scheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 3),
    child: Text(
      text,
      style: TextStyle(fontSize: 10.5, color: context.semantic.muted),
    ),
  );

  Widget _section(
    BuildContext context,
    String label,
    List<String> tags, {
    bool muted = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(context, label),
      Text(
        tags.join(', '),
        style: monoStyle(
          context,
          size: 11,
          color: muted ? context.semantic.muted : null,
        ),
      ),
    ],
  );

  /// One garment: the tag that gets written, and what makes it fire. A
  /// garment with no evidence is the interesting failure — the user listed
  /// it, the sample never showed it — so it says so instead of looking like
  /// a rule that works.
  Widget _garment(BuildContext context, AppLocalizations l10n, GarmentRule g) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final fires = g.evidence.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                fires ? Icons.check : Icons.remove,
                size: 12,
                color: fires ? scheme.primary : semantic.muted,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  g.tag,
                  style: monoStyle(
                    context,
                    size: 11,
                    color: fires ? null : semantic.muted,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 17),
            child: Text(
              fires
                  ? l10n.mergeRulesEvidence(g.evidence.join(', '))
                  : l10n.mergeRulesNeverWritten,
              style: TextStyle(
                fontSize: 10.5,
                height: 1.4,
                color: semantic.muted,
              ),
            ),
          ),
          if (g.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 17, top: 1),
              child: Text(
                g.note,
                style: TextStyle(
                  fontSize: 10.5,
                  height: 1.4,
                  fontStyle: FontStyle.italic,
                  color: semantic.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Confirmation bar for a pending write tool: shows what the assistant wants
/// to run and lets the user allow it once, allow everything this
/// conversation, or reject it.
class AgentConfirmBar extends StatelessWidget {
  const AgentConfirmBar({super.key, required this.chat});

  final AgentChatState chat;

  Future<void> _approve(BuildContext context, {bool all = false}) async {
    final pending = chat.pendingConfirm;
    if (pending == null) return;
    if (pending.toolName == 'apply_image_operation_plan') {
      final operations = chat.imageOperations;
      Object? decoded;
      try {
        decoded = jsonDecode(pending.argsJson);
      } on FormatException {
        chat.resolveConfirm(allow: false);
        return;
      }
      if (decoded is! Map<String, dynamic>) {
        chat.resolveConfirm(allow: false);
        return;
      }
      final plan = operations?.plans[decoded['id']];
      if (operations == null || plan == null) {
        chat.resolveConfirm(allow: false);
        return;
      }
      final approved = await showImageOperationReview(
        context,
        operations,
        plan,
      );
      if (!identical(chat.pendingConfirm, pending)) return;
      chat.resolveConfirm(allow: approved, allowAll: all && approved);
    } else {
      chat.resolveConfirm(allow: true, allowAll: all);
    }
  }

  static String _clip(String s) =>
      s.length <= 300 ? s : '${s.substring(0, 300)}…';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final pending = chat.pendingConfirm!;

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
              Icon(Icons.shield_outlined, size: 14, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.agentConfirmTitle,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(pending.toolName, style: monoStyle(context, size: 11.5)),
          if (pending.imageUndo case final review?) ...[
            Text('${review.count} ${l10n.imageProcessingImages}'),
            if (review.count > 0)
              Text(
                review.replace
                    ? l10n.imageProcessingHistoryWarning
                    : l10n.imageProcessingDerivedUndo,
              ),
          ],
          if (pending.scope.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 100),
              child: SingleChildScrollView(child: Text(pending.scope)),
            ),
          if (pending.argsJson.isNotEmpty && pending.argsJson != '{}')
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                _clip(pending.argsJson),
                style: monoStyle(context, size: 10.5, color: semantic.muted),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () => _approve(context),
                child: Text(l10n.agentConfirmAllow),
              ),
              const SizedBox(width: 6),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: const TextStyle(fontSize: 11.5),
                ),
                onPressed: () => _approve(context, all: true),
                child: Text(l10n.agentConfirmAllowAll),
              ),
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: scheme.error,
                  textStyle: const TextStyle(fontSize: 11.5),
                ),
                onPressed: () => chat.resolveConfirm(allow: false),
                child: Text(l10n.agentConfirmReject),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
