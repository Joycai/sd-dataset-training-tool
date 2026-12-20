import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../agent/agent_session.dart';
import '../agent/agent_tools.dart';
import '../agent/caption_edit_tools.dart';
import '../agent/caption_variant_tools.dart';
import '../agent/character_sheet.dart';
import '../agent/dataset_tools.dart';
import '../agent/image_preprocess_tools.dart';
import '../agent/json_caption_tools.dart';
import '../agent/media_tools.dart';
import '../agent/merge_rule_tools.dart';
import '../agent/tag_library_tools.dart';
import '../agent/tag_translation_tools.dart';
import '../models/agent_tool_pack.dart';
import '../models/caption_type.dart';
import '../models/llm_models.dart';
import '../models/merge_rules.dart';
import '../services/llm/llm_client.dart';
import '../services/llm/llm_client_factory.dart';
import 'ai_tagger_state.dart';
import 'app_state.dart';
import 'dataset_state.dart';
import 'image_operation_state.dart';
import 'tag_ops.dart';

enum AgentEntryKind { user, assistant, tool, notice, rules, reasoning }

/// What a notice row represents; the panel maps these to localized text.
enum AgentNoticeType {
  cancelled,
  error,
  reset,
  tokenCap,
  profileSwitched,
  retrySettingsChanged,
  turnLimitStopped,
  turnLimitContinued,

  /// The model's reply was cut off by the output token limit.
  outputTruncated,

  /// Old history was folded to fit the context window ([AgentChatEntry.text]
  /// carries the folded count).
  contextCompacted,

  /// Even fully folded the history exceeds the window; the request went out
  /// over-long (endpoints known to truncate silently stop the run instead).
  contextOverBudget,
}

/// One row in the chat transcript. Mutable: assistant text streams in and
/// tool entries flip from running to finished.
class AgentChatEntry {
  AgentChatEntry.user(String message) : kind = AgentEntryKind.user {
    text = message;
  }

  AgentChatEntry.assistant() : kind = AgentEntryKind.assistant;

  AgentChatEntry.tool(ChatToolCall call) : kind = AgentEntryKind.tool {
    toolName = call.name;
    toolArgs = call.argumentsJson;
    running = true;
  }

  AgentChatEntry.notice(
    AgentNoticeType type, [
    String message = '',
    bool canRetry = false,
  ]) : kind = AgentEntryKind.notice {
    noticeType = type;
    text = message;
    isError = type == AgentNoticeType.error;
    retryable = canRetry;
  }

  AgentChatEntry.rules(CharacterMergeRules proposed)
    : kind = AgentEntryKind.rules {
    rules = proposed;
  }

  /// The model's reasoning stream for one turn; text accumulates like an
  /// assistant bubble but renders as a collapsed muted block.
  AgentChatEntry.reasoning() : kind = AgentEntryKind.reasoning;

  final AgentEntryKind kind;
  AgentNoticeType? noticeType;

  /// Set on [AgentEntryKind.rules] rows only.
  CharacterMergeRules? rules;

  String text = '';
  String toolName = '';
  String toolArgs = '';
  String toolResult = '';
  bool running = false;
  bool isError = false;

  /// Error notices only: the run died on something worth trying again, and
  /// the card offers the button. Cleared once retried so the row stays in the
  /// transcript as a record of the failed attempt without a live button.
  bool retryable = false;
}

/// A write tool call waiting for the user's go-ahead; the panel renders it
/// as a confirmation bar and resolves the completer.
class PendingWriteConfirm {
  PendingWriteConfirm(this.toolName, this.argsJson, {this.scope = ''});

  final String scope;

  final String toolName;
  final String argsJson;
  final Completer<bool> completer = Completer();
}

/// A question the model asked via the ask_user tool; the panel renders the
/// options as buttons plus a free-form reply field. A null answer means the
/// question was dismissed/cancelled.
class PendingUserQuestion {
  PendingUserQuestion(this.question, this.options);

  final String question;
  final List<String> options;
  final Completer<String?> completer = Completer();
}

/// A run that has spent its turn budget, waiting for the user to say whether
/// to keep going. Unlike [PendingUserQuestion] the wording is the app's, not
/// the model's, so the panel owns the text and only the answer travels back.
class PendingContinue {
  PendingContinue(this.turnsUsed);

  /// Model turns the run has already spent — the number the card shows.
  final int turnsUsed;

  final Completer<AgentContinueDecision?> completer = Completer();
}

/// UI state of the assistant panel: the transcript, the running session, and
/// the LLM clients. Owned by the workbench alongside the other panel states.
class AgentChatState extends ChangeNotifier {
  AgentChatState({
    required this.app,
    required this.dataset,
    required this.tagOps,
    required this.aiTagger,
    this.imageOperations,
    Map<LlmApiKind, LlmClient>? clients,
  }) : _clients =
           clients ??
           {for (final kind in LlmApiKind.values) kind: createLlmClient(kind)};

  final AppState app;
  final DatasetState dataset;
  final TagOps tagOps;
  final AiTaggerState aiTagger;
  final ImageOperationState? imageOperations;

  final Map<LlmApiKind, LlmClient> _clients;

  final List<AgentChatEntry> entries = [];
  AgentSession? _session;
  bool _busy = false;
  bool _disposed = false;
  Completer<void>? _settled;
  bool _allowAllWrites = false;

  /// Non-null while a write tool waits for the user's decision.
  PendingWriteConfirm? pendingConfirm;

  /// Non-null while the ask_user tool waits for the user's answer.
  PendingUserQuestion? pendingQuestion;

  /// Non-null while a run that hit its turn limit waits to hear whether it
  /// should continue.
  PendingContinue? pendingContinue;

  bool get busy => _busy;
  int get totalTokens => _session?.totalUsage.total ?? 0;

  /// What the conversation has cost so far at the model's configured rates,
  /// in whatever currency the user typed them in; null when no pricing is
  /// tracked. This is the read side of [LlmPricing] — without it the rates
  /// in Settings are write-only.
  double? get estimatedCost {
    final session = _session;
    final pricing = session?.profile.pricing;
    if (session == null || pricing == null || pricing.isEmpty) return null;
    return pricing.costOf(session.totalUsage);
  }

  /// The cap the running conversation was created with — changing the
  /// setting mid-conversation must not make the footer disagree with the
  /// session that is actually enforcing it. 0 = uncapped.
  int get tokenCap => _session?.sessionTokenCap ?? app.agentSessionTokenCap;

  /// Backend the current/next session uses, split for the header: the
  /// provider reads as a label, the model as a code chip.
  String? get providerName => app.activeLlmPair?.$1.name;
  String? get modelLabel => app.activeLlmPair?.$2.label;

  bool get hasProfile => app.activeLlmProfile != null;

  /// Switches the backend from the panel itself. A conversation is bound to
  /// the backend it started on — the history was built for that model's tool
  /// schema, context window and (non-)vision tool set — so the running
  /// session is dropped. [send] would drop it anyway; doing it here lets the
  /// transcript say so instead of the next reply silently forgetting
  /// everything above it.
  Future<void> switchProfile(String id) async {
    if (app.activeLlmProfile?.id == id) return;
    await app.setActiveLlmProfile(id);
    if (_session != null) {
      _session!.stop();
      _session = null;
      _allowAllWrites = false;
      entries.add(
        AgentChatEntry.notice(
          AgentNoticeType.profileSwitched,
          app.activeLlmProfile?.name ?? '',
        ),
      );
    }
    // The header reads the name off AppState, which this state object does
    // not listen to; notify either way so it repaints.
    _touch();
  }

  /// Bumped on every transcript change; the panel uses it to auto-scroll.
  int revision = 0;

  Timer? _streamNotifyTimer;

  /// Streaming deltas arrive one per network chunk — often hundreds per
  /// reply — and every listener repaints the whole panel (and the dock's
  /// backdrop blur). One notification per ~2 frames is indistinguishable to
  /// the eye and keeps the UI thread out of the transcript's way.
  static const _streamNotifyInterval = Duration(milliseconds: 33);

  void _touch() {
    if (_disposed) return;
    revision++;
    // A structural change must not be reordered behind a pending delta tick.
    _streamNotifyTimer?.cancel();
    _streamNotifyTimer = null;
    notifyListeners();
  }

  /// [_touch] for text/reasoning deltas: coalesces bursts into at most one
  /// notification per [_streamNotifyInterval].
  void _touchCoalesced() {
    if (_disposed) return;
    revision++;
    if (_streamNotifyTimer != null) return;
    _streamNotifyTimer = Timer(_streamNotifyInterval, () {
      _streamNotifyTimer = null;
      notifyListeners();
    });
  }

  /// Runs the character-sheet skill: the form's answers become one task
  /// message, and the transcript shows [summary] in its place — the compiled
  /// task is several paragraphs of model-facing scaffolding that would bury
  /// the rest of the conversation.
  Future<void> startCharacterSheet(
    CharacterSheetInput input, {
    required String summary,
  }) async {
    if (_busy || app.activeLlmProfile == null) return;
    if (!app.isAgentToolPackEnabled(AgentToolPack.mergeRules)) {
      await app.updateAgentToolPack(AgentToolPack.mergeRules, true);
      if (_disposed || _busy || app.activeLlmProfile == null) return;
    }
    // If a session is already open from earlier turns without the merge-rules
    // pack, drop it so `send` builds a fresh session whose registry includes
    // `propose_merge_rules`.
    if (_session != null &&
        _session!.registry.find('propose_merge_rules') == null) {
      _session!.stop();
      _session = null;
      _allowAllWrites = false;
    }
    await send(buildCharacterSheetTask(input), display: summary);
  }

  Future<void> send(String input, {String? display}) async {
    final text = input.trim();
    if (text.isEmpty || _busy) return;
    final profile = app.activeLlmProfile;
    if (profile == null) return;

    // Model switch invalidates the conversation (history was built for the
    // previous backend); start fresh.
    if (_session != null &&
        jsonEncode(_session!.profile.toJson()) !=
            jsonEncode(profile.toJson())) {
      _session!.stop();
      _session = null;
      _allowAllWrites = false;
      entries.add(
        AgentChatEntry.notice(AgentNoticeType.profileSwitched, profile.name),
      );
    }
    _session ??= _createSession(profile);

    _busy = true;
    entries.add(AgentChatEntry.user(display ?? text));
    _touch();
    await _consume(_session!.run(text));
  }

  /// Whether the transcript ends in a failure the panel can offer to retry.
  bool get canRetry => !_busy && entries.isNotEmpty && entries.last.retryable;

  /// Sends the failed request again, with the conversation exactly as it was
  /// — no new user message, so a run that died three tool calls in picks up
  /// there rather than starting the task over.
  Future<void> retry() async {
    if (!canRetry) return;
    final session = _session;
    if (session == null) return;
    final profile = app.activeLlmProfile;
    if (profile == null ||
        jsonEncode(session.profile.toJson()) != jsonEncode(profile.toJson())) {
      // Restarting the task automatically could repeat completed writes.
      // A new request must explicitly begin a conversation with new settings.
      session.stop();
      _session = null;
      _allowAllWrites = false;
      entries.last.retryable = false;
      entries.add(AgentChatEntry.notice(AgentNoticeType.retrySettingsChanged));
      _touch();
      return;
    }
    // The notice stays as the record of the failed attempt; only its button
    // goes, so a second failure gets its own row and its own button.
    entries.last.retryable = false;
    _busy = true;
    _touch();
    await _consume(session.resume());
  }

  /// Feeds [_consume] a hand-built event stream, so the notification
  /// coalescing can be asserted without standing up a session and a client.
  @visibleForTesting
  Future<void> consumeEventsForTest(Stream<AgentUiEvent> events) =>
      _consume(events);

  Future<void> _consume(Stream<AgentUiEvent> events) async {
    _settled = Completer<void>();
    AgentChatEntry? assistant;
    AgentChatEntry? reasoning;
    // The entry AgentToolStarted created, held directly: execution is
    // serial, so the finished event always belongs to it. Searching the
    // transcript by name instead would need a fallback, and any fallback
    // writes the result onto some unrelated row.
    AgentChatEntry? runningTool;
    try {
      await for (final event in events) {
        if (_disposed) continue;
        var isDelta = false;
        switch (event) {
          case AgentTextDelta(:final text):
            isDelta = true;
            reasoning = null; // answer text ends the thinking block
            if (assistant == null) {
              assistant = AgentChatEntry.assistant();
              entries.add(assistant);
            }
            assistant.text += text;
          case AgentReasoningDelta(:final text):
            isDelta = true;
            if (reasoning == null) {
              reasoning = AgentChatEntry.reasoning();
              entries.add(reasoning);
            }
            reasoning.text += text;
          case AgentToolStarted(:final call):
            assistant = null; // next text delta starts a new bubble
            reasoning = null;
            runningTool = AgentChatEntry.tool(call);
            entries.add(runningTool);
          case AgentToolFinished(:final result):
            final entry = runningTool;
            runningTool = null;
            if (entry != null) {
              entry.running = false;
              entry.toolResult = result.text;
              entry.isError = result.isError;
            }
          case AgentOutputTruncated():
            assistant = null;
            entries.add(AgentChatEntry.notice(AgentNoticeType.outputTruncated));
          case AgentContextCompacted(
            :final folded,
            :final imagesDropped,
            :final stillOverBudget,
          ):
            assistant = null;
            if (folded > 0 || imagesDropped > 0) {
              entries.add(
                AgentChatEntry.notice(
                  AgentNoticeType.contextCompacted,
                  '${folded + imagesDropped}',
                ),
              );
            }
            // The silent-truncation case ends the run with an error instead,
            // so this row only ever means "sent anyway, may be rejected".
            if (stillOverBudget) {
              entries.add(
                AgentChatEntry.notice(AgentNoticeType.contextOverBudget),
              );
            }
          case AgentFinished(:final reason, :final message, :final retryable):
            _onFinished(reason, message, retryable);
        }
        if (isDelta) {
          _touchCoalesced();
        } else {
          _touch();
        }
      }
    } finally {
      _busy = false;
      _settled?.complete();
      _settled = null;
      // Drop a tool entry left spinning by an abnormal end.
      for (final e in entries) {
        e.running = false;
      }
      _touch();
    }
  }

  void _onFinished(AgentStopReason reason, String? message, bool retryable) {
    switch (reason) {
      case AgentStopReason.completed:
        break;
      case AgentStopReason.cancelled:
        entries.add(AgentChatEntry.notice(AgentNoticeType.cancelled));
      case AgentStopReason.tokenCap:
        // Its own notice: "session token cap (1000000) reached" tells the
        // user nothing about what to do, and the way out (raise the cap, or
        // start a fresh conversation) is not obvious.
        entries.add(AgentChatEntry.notice(AgentNoticeType.tokenCap));
      case AgentStopReason.maxTurns:
        // Reached only when the user answered "stop" on the continue card, so
        // it is a normal ending, not the error it used to be reported as.
        entries.add(AgentChatEntry.notice(AgentNoticeType.turnLimitStopped));
      case AgentStopReason.error:
        entries.add(
          AgentChatEntry.notice(
            AgentNoticeType.error,
            message ?? reason.name,
            retryable,
          ),
        );
    }
  }

  static const _singleImageCaptionWriteTools = {
    'write_caption',
    'reorder_caption',
    'write_caption_file',
  };

  static const _extensionArgKeys = [
    'extension',
    'source_extension',
    'target_extension',
    'expect_tags_from',
  ];

  /// Gate for write tools: transparent when confirmation is off or the user
  /// chose "allow all" for this conversation; otherwise blocks until the
  /// panel's confirmation bar resolves.
  Future<String> _writeSnapshot(AgentTool tool, ChatToolCall call) async {
    final identity = dataset.scopeIdentity;
    final root = app.browsingDirectory;
    final sink = _DigestSink();
    final hasher = sha256.startChunkedConversion(sink);
    void feed(String value) {
      final bytes = utf8.encode(value);
      hasher.add(utf8.encode('${bytes.length}:'));
      hasher.add(bytes);
      hasher.add(const [0]);
    }

    feed(identity);
    feed(root ?? '');
    feed(app.captionExtension);

    if (tool.writeGuard == WriteGuardScope.captions) {
      Map<String, dynamic>? args;
      var parsed = true;
      try {
        final decoded = call.argumentsJson.trim().isEmpty
            ? <String, dynamic>{}
            : jsonDecode(call.argumentsJson);
        if (decoded is Map<String, dynamic>) {
          args = decoded;
        } else {
          parsed = false;
        }
      } on FormatException {
        parsed = false;
      }

      final types = app.captionTypes;
      final extensions = <String>{};
      if (!parsed || call.name == 'undo_last_operation') {
        for (final t in types) {
          extensions.add(t.extension);
        }
      } else if (args != null) {
        for (final key in _extensionArgKeys) {
          final raw = args[key];
          if (raw is! String || raw.trim().isEmpty) continue;
          final matched = findCaptionType(types, raw);
          if (matched != null) extensions.add(matched.extension);
        }
      }
      if (extensions.isEmpty) {
        extensions.add(app.captionExtension);
      }

      List<String> targetImages;
      if (_singleImageCaptionWriteTools.contains(call.name) &&
          args != null &&
          root != null &&
          args['path'] is String) {
        final resolved = resolveImageKey(
          dataset,
          root,
          (args['path'] as String).trim(),
        );
        targetImages = resolved != null
            ? [resolved]
            : [for (final f in dataset.scopedFiles) f.path];
      } else {
        targetImages = [for (final f in dataset.scopedFiles) f.path];
      }

      final orderedExtensions = extensions.toList()..sort();
      for (final filePath in targetImages) {
        for (final ext in orderedExtensions) {
          final path = captionPathOf(filePath, ext);
          final text = await dataset.store.readCaption(path);
          feed(path);
          if (text == null) {
            hasher.add(const [0]);
          } else {
            hasher.add(const [1]);
            feed(text);
          }
        }
      }
    }

    hasher.close();
    if (identity != dataset.scopeIdentity) {
      throw StateError('Dataset scope changed');
    }
    return sink.value.toString();
  }

  Future<bool> _confirmWrite(AgentTool tool, ChatToolCall call) async {
    if (!app.agentConfirmWrites || _allowAllWrites) return true;
    final session = _session;
    final checkCaptions = tool.writeGuard == WriteGuardScope.captions;
    try {
      if (checkCaptions) await tagOps.beforeMutate?.call();
      final before = await _writeSnapshot(tool, call);
      if (session != _session || session?.cancelled == true || _disposed) {
        return false;
      }
      final pending = PendingWriteConfirm(
        call.name,
        call.argumentsJson,
        scope:
            '${dataset.rootPath ?? ''} / ${dataset.activeSubdirectory ?? '*'} '
            '(${dataset.scopedFiles.length}, ${dataset.captionExtension})',
      );
      pendingConfirm = pending;
      _touch();
      final allowed = await pending.completer.future;
      pendingConfirm = null;
      _touch();
      if (!allowed ||
          session != _session ||
          session?.cancelled == true ||
          _disposed) {
        return false;
      }
      if (checkCaptions) await tagOps.beforeMutate?.call();
      final unchanged = before == await _writeSnapshot(tool, call);
      if (!unchanged) {
        _allowAllWrites = false;
        entries.add(
          AgentChatEntry.notice(
            AgentNoticeType.error,
            'Dataset scope or captions changed while approval was pending; prepare the operation again.',
          ),
        );
        _touch();
      }
      return unchanged;
    } catch (e) {
      pendingConfirm = null;
      if (!_disposed) {
        entries.add(AgentChatEntry.notice(AgentNoticeType.error, '$e'));
        _touch();
      }
      return false;
    }
  }

  /// Called by the confirmation bar. [allowAll] upgrades this conversation
  /// to unattended writes.
  void resolveConfirm({required bool allow, bool allowAll = false}) {
    final pending = pendingConfirm;
    if (pending == null) return;
    if (allow && allowAll) _allowAllWrites = true;
    if (!pending.completer.isCompleted) pending.completer.complete(allow);
  }

  /// Called by the question card; null dismisses the question (the model is
  /// told the user declined to answer).
  void resolveQuestion(String? answer) {
    final pending = pendingQuestion;
    if (pending == null) return;
    if (!pending.completer.isCompleted) pending.completer.complete(answer);
  }

  /// Gate for the turn limit: parks the run until the panel's continue card
  /// answers. Per-image work (tag this one, then the next…) legitimately
  /// costs one turn per image, so the limit is a checkpoint rather than a
  /// ceiling — but an unattended loop still cannot pass it.
  Future<AgentContinueDecision?> _confirmContinue(int turnsUsed) async {
    final pending = PendingContinue(turnsUsed);
    pendingContinue = pending;
    _touch();
    final decision = await pending.completer.future;
    pendingContinue = null;
    if (decision != null) {
      entries.add(
        AgentChatEntry.notice(AgentNoticeType.turnLimitContinued, '$turnsUsed'),
      );
    }
    _touch();
    return decision;
  }

  /// Called by the continue card; null stops the run.
  void resolveContinue(AgentContinueDecision? decision) {
    final pending = pendingContinue;
    if (pending == null) return;
    if (!pending.completer.isCompleted) pending.completer.complete(decision);
  }

  /// The UI-bound ask_user tool: blocks the agent loop until the user picks
  /// an option (or types a custom reply) in the panel's question card.
  AgentTool _buildAskUserTool() => AgentTool(
    spec: const AgentToolSpec(
      name: 'ask_user',
      description:
          'Ask the user a question and wait for their answer. Use this '
          'whenever you need a decision or clarification before '
          'proceeding (e.g. choosing between cleanup strategies) '
          'instead of ending your reply with an open question. Provide '
          '2-5 short, concrete options when the answer space is known; '
          'the user can always type a custom reply.',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'question': {'type': 'string'},
          'options': {
            'type': 'array',
            'items': {'type': 'string'},
            'description': 'short choice labels, max 5',
          },
        },
        'required': ['question'],
      },
    ),
    handler: (args) async {
      final question = requireString(args, 'question');
      final options = optStringList(args, 'options', maxLength: 5);
      final pending = PendingUserQuestion(question, options);
      pendingQuestion = pending;
      _touch();
      final answer = await pending.completer.future;
      pendingQuestion = null;
      _touch();
      if (answer == null) {
        return toolError(
          'the user dismissed the question without '
          'answering; proceed with your best judgment or finish',
        );
      }
      return toolOk({'answer': answer});
    },
  );

  /// Sink for `propose_merge_rules`: persists the proposal and drops a review
  /// card into the transcript. Unlike the write tools this is not gated by a
  /// confirmation — it touches no caption, and the card *is* the review.
  Future<CharacterMergeRules> _saveMergeRules(CharacterMergeRules rules) async {
    final stored = await app.saveMergeRules(rules);
    entries.add(AgentChatEntry.rules(stored));
    _touch();
    return stored;
  }

  /// The tools the next conversation with [profile] would be handed.
  ///
  /// Split out of [_createSession] so the gating — which caption formats and
  /// which optional packs earn a place — can be asserted without standing up
  /// a whole session.
  @visibleForTesting
  ToolRegistry buildRegistry(LlmProviderProfile profile) {
    final deps = DatasetToolsDeps(
      dataset: dataset,
      rootDir: () => app.browsingDirectory,
      libraryTags: () => app.commonTags,
      tagGroups: () => app.tagGroups,
      captionTypes: () => app.enabledCaptionTypes,
    );
    // With a single tag-list type the variant tools are pure noise in the
    // prompt. A lone JSON or prose type is a different story: the tag tools
    // cannot rewrite those files at all, so the raw read/write tools are the
    // only ones that work. Types enabled mid-conversation arrive with the
    // next session.
    final multiType = app.enabledCaptionTypes.length > 1;
    final structuredTypes = app.enabledCaptionTypes.any(
      (t) => !t.format.isTagList,
    );
    final jsonTypes = app.enabledCaptionTypes.any(
      (t) => t.format == CaptionFormat.json,
    );
    return ToolRegistry([
      ...buildReadOnlyTools(deps),
      if (imageOperations case final operations?)
        ...buildImagePreprocessTools(
          operations,
          supportsVision: profile.supportsVision,
        ),
      ...buildWriteTools(deps, tagOps),
      // Unconditional despite living beside the variant tools: editing tags in
      // bulk is core, and it takes an extension only so a non-active type is
      // reachable too.
      ...buildCaptionEditTools(deps, tagOps),
      if (multiType || structuredTypes)
        ...buildCaptionVariantTools(deps, tagOps),
      if (jsonTypes) ...buildJsonCaptionTools(deps, tagOps),
      ...buildTaggerTools(deps, aiTagger),
      if (profile.supportsVision) ...buildVisionTools(deps),
      // Optional packs. Their schemas ride along on every single turn, so a
      // pack the user never asks for is a standing tax on the context window,
      // not a one-off — see AgentToolPack.
      if (app.isAgentToolPackEnabled(AgentToolPack.mergeRules))
        ...buildMergeRuleTools(_saveMergeRules),
      if (app.isAgentToolPackEnabled(AgentToolPack.tagLibrary))
        ...buildTagLibraryTools(
          TagLibraryToolsDeps(
            libraryTags: () => app.commonTags,
            tagGroups: () => app.tagGroups,
            addTags: app.addCommonTags,
            removeTags: app.removeCommonTags,
            createGroup: app.createTagGroup,
            updateGroup: app.updateTagGroup,
            deleteGroup: app.deleteTagGroup,
            reorderGroups: app.setTagGroupOrder,
            moveTags: app.moveTagsToGroup,
          ),
        ),
      if (app.isAgentToolPackEnabled(AgentToolPack.tagTranslation))
        ...buildTagTranslationTools(
          TagTranslationToolsDeps(
            glossary: app.tagTranslations,
            dictionary: app.tagDictionary,
            dataset: dataset,
            libraryTags: () => app.commonTags,
          ),
        ),
      _buildAskUserTool(),
    ]);
  }

  AgentSession _createSession(LlmProviderProfile profile) {
    final multiType = app.enabledCaptionTypes.length > 1;
    // Any non-default format has to reach the prompt even when it is the only
    // type: an Anima Tag caption written with the plain tag grammar loses its
    // natural-language tail, and the model can only know that from here.
    final specialFormats = app.enabledCaptionTypes.any(
      (t) => t.format != CaptionFormat.tags,
    );
    final jsonTypes = app.enabledCaptionTypes.any(
      (t) => t.format == CaptionFormat.json,
    );
    final root = app.browsingDirectory;
    final scope = dataset.activeSubdirectory;
    final summary = root == null
        ? 'no dataset directory is open yet'
        : '$root — ${dataset.totalCount} images '
              '(${dataset.taggedCount} captioned), '
              '${dataset.datasetTags.length} unique tags'
              // Only the counts above are scoped, so say so here rather than
              // letting them read as the whole dataset's.
              '${scope == null ? '' : '; scope: subdirectory '
                        '"${scope.isEmpty ? '.' : scope}" only'}';
    return AgentSession(
      client: _clients[profile.kind]!,
      registry: buildRegistry(profile),
      profile: profile,
      sessionTokenCap: app.agentSessionTokenCap,
      systemPrompt: buildAgentSystemPrompt(
        localeName: app.currentLocale.languageCode == 'zh'
            ? 'Chinese (简体中文)'
            : 'English',
        datasetSummary: summary,
        captionExtension: app.captionExtension,
        captionTypesSummary: multiType || specialFormats
            ? [
                for (final t in app.enabledCaptionTypes)
                  '${t.label} (${t.extension}'
                      '${switch (t.format) {
                        CaptionFormat.tags => '',
                        CaptionFormat.animaTag => ', anima tag format: comma-separated tags, then a '
                            'period, then one natural-language sentence '
                            '("1girl, smile. A girl smiles.") — the '
                            'sentence is never a tag and always last',
                        CaptionFormat.json => ', json format',
                        CaptionFormat.prose => ', natural-language prose',
                      }})'
                      '${t.extension == app.captionExtension ? ', active' : ''}',
              ].join('; ')
            : null,
        jsonToolsEnabled: jsonTypes,
        visionEnabled: profile.supportsVision,
        imagePreprocessEnabled: imageOperations != null,
        libraryToolsEnabled: app.isAgentToolPackEnabled(
          AgentToolPack.tagLibrary,
        ),
        translationToolsEnabled: app.isAgentToolPackEnabled(
          AgentToolPack.tagTranslation,
        ),
      ),
      captureExecutionGuard: () {
        final generation = dataset.generation;
        final runRoot = app.browsingDirectory;
        return () =>
            generation != dataset.generation || runRoot != app.browsingDirectory
            ? 'dataset changed during this run; send a new request'
            : null;
      },
      confirmWrite: _confirmWrite,
      confirmContinue: _confirmContinue,
    );
  }

  Future<void> stopAndWait() async {
    stopRun();
    await _settled?.future;
  }

  void stopRun() {
    // Unblock pending interactions first, or the session cannot wind down.
    resolveConfirm(allow: false);
    resolveQuestion(null);
    resolveContinue(null);
    _session?.stop();
  }

  /// Clears the conversation. With [datasetSwitched] a reset notice is shown
  /// as the first row (the dataset changed under a live conversation).
  void resetSession({bool datasetSwitched = false}) {
    resolveConfirm(allow: false);
    resolveQuestion(null);
    resolveContinue(null);
    _session?.stop();
    _session = null;
    _allowAllWrites = false;
    entries.clear();
    if (datasetSwitched) {
      entries.add(AgentChatEntry.notice(AgentNoticeType.reset));
    }
    _touch();
  }

  @override
  void dispose() {
    _disposed = true;
    _streamNotifyTimer?.cancel();
    resolveConfirm(allow: false);
    resolveQuestion(null);
    resolveContinue(null);
    _session?.stop();
    for (final c in _clients.values) {
      c.dispose();
    }
    super.dispose();
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}
