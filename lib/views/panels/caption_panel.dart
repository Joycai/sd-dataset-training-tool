import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/caption_type.dart';
import '../../state/ai_tagger_state.dart';
import '../../state/editor_session.dart';
import '../../theme/app_theme.dart';
import '../../utils/platform_shortcuts.dart';
import '../../widgets/json_caption_view.dart';
import '../../widgets/panel_widgets.dart';
import '../dialogs/ai_params_dialog.dart';
import '../workbench/shortcut_relay.dart';
import 'ai_compare_view.dart';
import 'caption_items_view.dart';

/// Center-bottom: the caption editor. Two views of the same caption — raw
/// text and a reorderable tag grid — plus a live save-state indicator.
class CaptionPanel extends StatefulWidget {
  const CaptionPanel({super.key, this.shortcutRelay});

  /// Lets workbench-level shortcuts trigger the AI run implemented here.
  final ShortcutRelay? shortcutRelay;

  @override
  State<CaptionPanel> createState() => _CaptionPanelState();
}

class _CaptionPanelState extends State<CaptionPanel> {
  static const _tabText = 0;
  static const _tabTags = 1;

  int _tab = _tabTags;

  /// Tags-tab interaction mode: false = edit (click to edit, long-press to
  /// drag), true = sort (drag immediately, no editing). Lives on the panel
  /// state so it survives image switches.
  bool _sortMode = false;

  final TextEditingController _addTagController = TextEditingController();
  final FocusNode _addTagFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.shortcutRelay?.runAiForCurrentImage = _runAi;
  }

  @override
  void dispose() {
    widget.shortcutRelay?.runAiForCurrentImage = null;
    _addTagController.dispose();
    _addTagFocus.dispose();
    super.dispose();
  }

  /// Runs AI interrogation for the current image. Bootstraps the model list
  /// on first use; opens the params dialog when no model can be resolved.
  Future<void> _runAi() async {
    final ai = context.read<AiTaggerState>();
    final session = context.read<EditorSession>();
    final image = session.image;
    if (image == null || session.hasFailedRead || ai.running) return;
    // A JSON document could not be serialized back from a flat result, so it
    // has no AI path at all. Prose has one, but not this one: a caption
    // model's sentences, not danbooru tags stapled onto them.
    if (session.format == CaptionFormat.prose) {
      await _describeIntoProse(ai, session, image);
      return;
    }
    if (!session.format.isTagList) return;

    if (!await _ensureModel(ai)) return;
    if (!mounted) return;
    // The mirror of the guard in [_describeIntoProse]: a caption model answers
    // with a sentence, and one sentence written into a tag caption re-parses
    // into junk tags at every comma inside it. The model is the user's choice,
    // so say so instead of writing it. A server that reports no category is
    // trusted, same as the other direction.
    if (ai.modelMismatches(wantCaption: false)) {
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.aiTagModelRequired)));
      await showAiParamsDialog(context, ai);
      return;
    }

    // Compare mode lives in the tags tab; make it visible right away so the
    // running indicator shows where the result will land.
    setState(() => _tab = _tabTags);
    final hadResult = ai.hasResultFor(image.path);
    ai.enterCompareMode();
    final ok = await ai.interrogate(image);
    if (!ok) {
      // Don't strand the user on an empty compare view.
      if (!hadResult) ai.exitCompareMode();
      if (mounted && ai.lastError != null) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.aiFailed(ai.lastError!))));
      }
    }
  }

  /// Makes sure a model is selected, fetching the list on first use. Returns
  /// false when none could be resolved — the user has been told and left in
  /// the params dialog.
  Future<bool> _ensureModel(AiTaggerState ai) async {
    if (ai.modelName != null) return true;
    await ai.refreshModels();
    if (!mounted) return false;
    if (ai.modelName != null) return true;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ai.lastError == null
              ? l10n.aiNoModelSelected
              : l10n.aiFailed(ai.lastError!),
        ),
      ),
    );
    await showAiParamsDialog(context, ai);
    return false;
  }

  /// The prose counterpart of [_runAi]: a caption model describes the image
  /// and the description is appended to the caption, split into sentences by
  /// the same parser the add-a-sentence field uses. No compare view — that
  /// one diffs tag sets, and a paragraph is not one.
  Future<void> _describeIntoProse(
    AiTaggerState ai,
    EditorSession session,
    File image,
  ) async {
    final target = session.captionTarget;
    if (!await _ensureModel(ai)) return;
    if (!mounted || session.captionTarget != target) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    // A booru tagger would answer with tags, and they would land here as
    // sentences. The model is the user's choice, so say so instead of
    // writing it. A server that reports no category is trusted — the same
    // fallback the params dialog's threshold block uses.
    if (ai.modelMismatches(wantCaption: true)) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.aiCaptionModelRequired)),
      );
      await showAiParamsDialog(context, ai);
      return;
    }

    // The sentences tab is where the result lands; showing it up front puts
    // the running indicator next to it.
    setState(() => _tab = _tabTags);
    final text = await ai.describe(image);
    if (!mounted || session.captionTarget != target) return;
    if (text == null) {
      if (ai.lastError != null) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.aiFailed(ai.lastError!))),
        );
      }
      return;
    }
    if (text.trim().isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.aiDescribeEmpty)));
      return;
    }
    session.addTagsFromInput(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final session = context.watch<EditorSession>();
    final ai = context.watch<AiTaggerState>();
    // Each format gets its own second tab: a tag grid, a read-only JSON view
    // for documents the tag grammar cannot rebuild, or a sentence list for
    // prose. The text tab always edits the raw file.
    final format = session.format;
    final isJson = format == CaptionFormat.json;
    final isProse = format == CaptionFormat.prose;

    // The editor is a panel under the canvas, not a floating card: one
    // hairline separates them and the fill runs to the window edges.
    return Container(
      decoration: BoxDecoration(
        color: semantic.panel,
        border: Border(top: BorderSide(color: semantic.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 7, 10, 7),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // On narrow center columns the labelled buttons collapse to
                // icons so the toolbar never overflows. Compare mode adds a
                // second labelled button, so it needs the wider budget —
                // one flat threshold would either overflow there or hide the
                // AI label at widths that comfortably fit it.
                //
                // The budgets have to include the save indicator: it is up to
                // 130 wide, it is not a flex child, and it appears the moment
                // anything is edited or saved. Sized for the wider of the two
                // locales (English) with headroom; toolbar_overflow_test
                // sweeps every width to keep them honest.
                //
                // Prose labels the AI button with what it produces there —
                // "AI describe", ~48px wider than "AI tag" in English — so it
                // may only stay labelled that much later. Compact widths draw
                // both as the same icon, so nothing below this cares.
                final labelExtra = isProse ? 48.0 : 0.0;
                final compact =
                    constraints.maxWidth <
                    (ai.compareMode ? 680 : 480) + labelExtra;
                // How much the save indicator may take. It is not a flex
                // child — the count owns the only flex slot — so a fixed cap
                // is what overflowed: below a certain width there is simply
                // no room for 130px of "unsaved changes". Handing it whatever
                // is left over lets it ellipsize down and then disappear
                // instead of pushing the toolbar past its edge. Non-compact
                // widths reserve the full cap by construction (see above).
                final indicatorRoom = compact
                    ? (constraints.maxWidth - (ai.compareMode ? 300.0 : 264.0))
                          .clamp(0.0, 130.0)
                    : 130.0;
                // Narrower than this the icon and its gap are all that would
                // fit, which reads as a glitch rather than as a status.
                final showSaveState = indicatorRoom >= 40;
                // Narrower still and even the icon-only toolbar is over
                // budget, because the tab control's 128 and the buttons are
                // all rigid. The tag count yields its slot so the tab control
                // can shrink into it — the tags themselves are right below,
                // so the count is the cheapest thing to drop, and handing its
                // flex slot straight over keeps exactly one flex child in the
                // row (see below).
                final tight =
                    constraints.maxWidth < (ai.compareMode ? 310 : 266);
                final tabs = SegmentedControl<int>(
                  value: _tab,
                  onChanged: (value) => setState(() => _tab = value),
                  fontSize: AppText.secondary,
                  segments: [
                    SegmentedOption(
                      value: _tabTags,
                      label: isJson
                          ? l10n.jsonTab
                          : isProse
                          ? l10n.sentencesTab
                          : l10n.tagsTab,
                    ),
                    SegmentedOption(value: _tabText, label: l10n.textTab),
                  ],
                );
                return Row(
                  children: [
                    // The tab control ellipsizes its own labels, so letting it
                    // take the flex slot degrades it instead of the toolbar.
                    if (tight)
                      Expanded(child: tabs)
                    else
                      SizedBox(width: 128, child: tabs),
                    const SizedBox(width: 12),
                    // Exactly one flex child at any width. Pairing the count
                    // with a second flex child would hand half the slack to
                    // the save indicator even when that renders nothing, and
                    // the count would ellipsize with room to spare.
                    if (!tight)
                      Expanded(
                        child: Text(
                          // The Anima Tag description is not a tag, so it is
                          // not in the count either.
                          isProse
                              ? l10n.sentenceCount(session.tags.length)
                              : l10n.tagCount(session.captionTags.length),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: monoStyle(
                            context,
                            size: AppText.small,
                            color: semantic.muted,
                          ),
                        ),
                      ),
                    if (showSaveState)
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: indicatorRoom),
                        child: _SaveStateIndicator(
                          session: session,
                          l10n: l10n,
                        ),
                      ),
                    const SizedBox(width: 10),
                    // Compare mode is a global flag; its exit control sits up
                    // here (not inside the compare view) so it doesn't read
                    // as a per-image action.
                    if (ai.compareMode) ...[
                      compact
                          ? IconButton(
                              icon: const Icon(Icons.compare_arrows, size: 16),
                              tooltip: l10n.aiExitCompareTooltip,
                              color: Theme.of(context).colorScheme.primary,
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(
                                minWidth: 30,
                                minHeight: 30,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: ai.exitCompareMode,
                            )
                          : Tooltip(
                              message: l10n.aiExitCompareTooltip,
                              child: FilledButton.tonalIcon(
                                onPressed: ai.exitCompareMode,
                                icon: const Icon(
                                  Icons.compare_arrows,
                                  size: 14,
                                ),
                                label: Text(
                                  l10n.aiExitCompare,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  minimumSize: const Size(0, 28),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ),
                      const SizedBox(width: 4),
                    ],
                    _AiRunButton(
                      ai: ai,
                      // JSON is the one format with no AI path: its documents
                      // cannot be rebuilt from a flat result.
                      enabled:
                          session.hasImage &&
                          !session.hasFailedRead &&
                          !ai.running &&
                          !isJson,
                      describe: isProse,
                      compact: compact,
                      onPressed: _runAi,
                      l10n: l10n,
                    ),
                    const SizedBox(width: 6),
                    _OutlinedIconButton(
                      icon: Icons.tune,
                      tooltip: l10n.aiParamsTitle,
                      onPressed: () => showAiParamsDialog(context, ai),
                    ),
                  ],
                );
              },
            ),
          ),
          Container(height: 1, color: semantic.line),
          Expanded(
            child: !session.hasImage
                ? Center(
                    child: Text(
                      l10n.selectImageHint,
                      style: TextStyle(fontSize: 12.5, color: semantic.muted),
                    ),
                  )
                // Only the visible tab is built. This used to be an
                // IndexedStack keeping both alive, which made every session
                // notification (each keystroke) lay out the hidden sibling
                // too — the full-caption TextField while editing tags, the
                // whole chip wrap while typing text. Nothing durable lives in
                // the hidden subtree: the text rides in
                // session.captionController either way.
                : _buildActiveTab(
                    session,
                    ai,
                    l10n,
                    isJson: isJson,
                    isProse: isProse,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveTab(
    EditorSession session,
    AiTaggerState ai,
    AppLocalizations l10n, {
    required bool isJson,
    required bool isProse,
  }) {
    if (session.hasFailedRead) {
      return Center(child: Text(l10n.captionReadFailed));
    }
    if (_tab == _tabText) return _buildTextView(session, l10n);
    if (isJson) return JsonCaptionView(text: session.captionController.text);
    // Compare mode is a global flag, but it only makes sense for images that
    // actually have (or are getting) a result — other images keep the normal
    // tags view.
    if (!isProse &&
        ai.compareMode &&
        (ai.running || ai.hasResultFor(session.image!.path))) {
      return AiCompareView(onRunAi: _runAi);
    }
    return CaptionItemsView(
      controller: _addTagController,
      focusNode: _addTagFocus,
      sortMode: _sortMode,
      onToggleSort: () => setState(() => _sortMode = !_sortMode),
    );
  }

  Widget _buildTextView(EditorSession session, AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: TextField(
        controller: session.captionController,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        style: const TextStyle(fontSize: 13, height: 1.6),
        decoration: InputDecoration(
          hintText: session.format == CaptionFormat.prose
              ? l10n.captionHintProse
              : l10n.captionHint,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}

class _AiRunButton extends StatelessWidget {
  const _AiRunButton({
    required this.ai,
    required this.enabled,
    required this.describe,
    required this.compact,
    required this.onPressed,
    required this.l10n,
  });

  final AiTaggerState ai;
  final bool enabled;

  /// Prose captions get a caption model's description, not tags — the label
  /// says which of the two this run produces.
  final bool describe;
  final bool compact;
  final VoidCallback onPressed;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final label = ai.running
        ? (describe ? l10n.aiDescribing : l10n.aiInterrogating)
        : (describe ? l10n.aiDescribeButton : l10n.aiInterrogateButton);
    final icon = ai.running
        ? SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
              strokeWidth: 1.5,
              color: compact
                  ? semantic.muted
                  : Theme.of(context).colorScheme.onPrimary,
            ),
          )
        : const Icon(Icons.auto_awesome, size: 14);

    if (compact) {
      return IconButton(
        icon: icon,
        tooltip: '$label ($primaryModifierLabel+E)',
        onPressed: enabled ? onPressed : null,
        color: Theme.of(context).colorScheme.primary,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        padding: EdgeInsets.zero,
      );
    }

    // The one filled, accented control in the editor: AI tagging is the
    // primary action of this toolbar.
    return Tooltip(
      message: '$label ($primaryModifierLabel+E)',
      child: FilledButton.icon(
        onPressed: enabled ? onPressed : null,
        icon: icon,
        label: Text(
          label,
          style: const TextStyle(
            fontSize: AppText.secondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        style: FilledButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          minimumSize: const Size(0, 28),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.input),
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}

class _SaveStateIndicator extends StatelessWidget {
  const _SaveStateIndicator({required this.session, required this.l10n});

  final EditorSession session;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    IconData? icon;
    Widget? leading;
    String text;
    Color color;
    String? tooltip;

    switch (session.saveState) {
      case SaveState.dirty:
        icon = Icons.edit_outlined;
        text = l10n.unsavedChanges;
        color = semantic.warn;
      case SaveState.saving:
        leading = SizedBox(
          width: 11,
          height: 11,
          child: CircularProgressIndicator(
            strokeWidth: 1.5,
            color: semantic.muted,
          ),
        );
        text = l10n.savingNow;
        color = semantic.muted;
      case SaveState.error:
        icon = Icons.error_outline;
        text = session.hasFailedRead ? l10n.captionReadFailed : l10n.saveFailed;
        color = scheme.error;
        tooltip = session.lastError;
      case SaveState.saved:
      case SaveState.clean:
        // Nothing saved yet in this session: the toolbar's tag count already
        // says everything there is to say.
        if (session.lastSavedAt == null) return const SizedBox.shrink();
        icon = Icons.check_circle_outline;
        final t = session.lastSavedAt!;
        final hhmm =
            '${t.hour.toString().padLeft(2, '0')}:'
            '${t.minute.toString().padLeft(2, '0')}';
        text = l10n.savedAt(hhmm);
        color = semantic.ok;
    }

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ?leading,
        if (icon != null) Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: monoStyle(context, size: AppText.small, color: color),
          ),
        ),
      ],
    );

    return tooltip == null ? row : Tooltip(message: tooltip, child: row);
  }
}

/// Outlined square icon button — the secondary partner to the filled AI
/// action in the editor toolbar.
class _OutlinedIconButton extends StatelessWidget {
  const _OutlinedIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: semantic.line),
              borderRadius: BorderRadius.circular(AppRadii.input),
            ),
            child: Icon(icon, size: 15, color: semantic.muted),
          ),
        ),
      ),
    );
  }
}
