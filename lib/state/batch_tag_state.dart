import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/ai_tagger_models.dart';
import '../models/caption_type.dart';
import '../models/merge_rules.dart';
import '../models/operation_context.dart';
import '../services/ai_tagger_service.dart';
import '../services/settings_service.dart';
import '../utils/tag_text.dart';
import 'ai_tagger_state.dart';
import 'dataset_state.dart';
import 'tag_ops.dart';

/// How batch tagging combines AI predictions with a file's existing tags.
enum BatchTagMode {
  /// Predictions replace the existing tags; a preserved-tag list and a
  /// keep-first-N count decide which existing tags survive.
  overwrite,

  /// Predictions not already present are appended after the existing tags;
  /// blacklisted predictions are dropped.
  append,

  /// Caption files are left untouched: predictions are only cached on
  /// [AiTaggerState] and compare mode is entered when the run finishes, so
  /// every image can be reviewed side-by-side.
  recognizeOnly,

  /// Each caption is rebuilt from a saved character sheet plus the
  /// predictions, per [applyMergeRules]. The rule set decides what is written;
  /// the existing caption is replaced, not merged into.
  characterSheet,
}

/// The per-run configuration of a batch tagging pass. Pure data so the merge
/// is unit-testable without any state object.
class BatchTagConfig {
  const BatchTagConfig({
    required this.mode,
    this.preservedTags = const [],
    this.keepFirstN = 0,
    this.blacklist = const [],
    this.rules,
    this.evidenceThreshold = kDefaultEvidenceThreshold,
  });

  final BatchTagMode mode;

  /// Overwrite mode: existing tags matching this list (case-insensitively)
  /// survive the overwrite.
  final List<String> preservedTags;

  /// Overwrite mode: the first N existing tags survive regardless of the
  /// preserved list (kohya keep-tokens style).
  final int keepFirstN;

  /// Append mode: predictions matching this list are never appended.
  final List<String> blacklist;

  /// Character-sheet mode: the rule set to apply. A run in that mode with no
  /// rules is refused rather than treated as a no-op.
  final CharacterMergeRules? rules;

  /// Character-sheet mode: the confidence garment evidence must clear.
  final double evidenceThreshold;
}

/// Merges AI [predicted] tags into [current] according to [config]. Returns
/// the new tag list, or null when the file would not change — mirroring the
/// TagOps transform contract so unchanged files are never rewritten.
///
/// Matching is case-insensitive everywhere; the surviving spelling is the one
/// that appears first (existing tags win over predictions).
List<String>? mergeBatchTags({
  required List<String> current,
  required List<String> predicted,
  required BatchTagConfig config,
}) {
  final List<String> next;
  switch (config.mode) {
    case BatchTagMode.overwrite:
      final preserved = config.preservedTags
          .map((t) => t.toLowerCase())
          .toSet();
      final kept = <String>[];
      for (var i = 0; i < current.length; i++) {
        final tag = current[i];
        if (i < config.keepFirstN || preserved.contains(tag.toLowerCase())) {
          kept.add(tag);
        }
      }
      final seen = kept.map((t) => t.toLowerCase()).toSet();
      next = [...kept, ...predicted.where((t) => seen.add(t.toLowerCase()))];
    case BatchTagMode.append:
      final blacklist = config.blacklist.map((t) => t.toLowerCase()).toSet();
      final seen = current.map((t) => t.toLowerCase()).toSet();
      next = [
        ...current,
        ...predicted.where(
          (t) =>
              !blacklist.contains(t.toLowerCase()) && seen.add(t.toLowerCase()),
        ),
      ];
    case BatchTagMode.recognizeOnly:
      // Recognize-only never touches captions; the run stores predictions on
      // AiTaggerState instead of merging them here.
      return null;
    case BatchTagMode.characterSheet:
      // Needs the confidences this signature has already thrown away; the
      // run calls applyMergeRules directly.
      return null;
  }
  return listEquals(next, current) ? null : next;
}

/// Why an accepted batch ended before processing all requested files.
enum BatchStopReason { cancelled, rescanned }

/// Runs a whole-dataset AI tagging pass: interrogates every target image
/// sequentially (the server holds a global interrogation lock), merges the
/// predictions into each caption file per [BatchTagConfig], and reports the
/// rewrites as one undoable [TagOperation].
///
/// Server URL, model, threshold, normalization and the global ignore list all
/// follow [AiTaggerState] so batch runs behave exactly like single-image runs.
class BatchTagState extends ChangeNotifier {
  BatchTagState({
    required this.dataset,
    required this.ai,
    required SettingsService settings,
    AiTaggerService? service,
    this.beforeMutate,
    this.mutationBusy,
    this.tagOps,
    this.onOperation,
    this.onCaptionsChanged,
  }) : _settings = settings,
       _service = service ?? AiTaggerService();

  final DatasetState dataset;
  final bool Function()? mutationBusy;

  /// Reserve the same writer as manual edits and history replay, including
  /// the interval between the first disk write and recording the whole run.
  final TagOps? tagOps;
  final AiTaggerState ai;
  final SettingsService _settings;
  final AiTaggerService _service;

  /// Awaited before any disk mutation; the workbench flushes the editor
  /// session here so pending edits are not silently overwritten.
  /// A failed flush returns false and prevents the entire rewrite.
  Future<bool> Function()? beforeMutate;

  /// Receives the finished run as one operation for the undo history.
  void Function(TagOperation op)? onOperation;

  /// Reports every image whose caption file was rewritten, so the currently
  /// open image can be reloaded from disk.
  void Function(Set<String> imagePaths)? onCaptionsChanged;

  // --- Persisted configuration ----------------------------------------

  BatchTagMode _mode = BatchTagMode.append;
  List<String> _preservedTags = [];
  int _keepFirstN = 0;
  List<String> _blacklist = [];
  String? _rulesId;
  double _evidenceThreshold = kDefaultEvidenceThreshold;

  BatchTagMode get mode => _mode;
  List<String> get preservedTags => _preservedTags;
  int get keepFirstN => _keepFirstN;
  List<String> get blacklist => _blacklist;

  /// Id of the character-sheet rule set to apply, or null when none is
  /// chosen. The rule sets themselves live on AppState; this only remembers
  /// the choice, so a deleted rule set simply stops resolving.
  String? get rulesId => _rulesId;

  double get evidenceThreshold => _evidenceThreshold;

  /// Supplies the chosen rule set at run time. Set by the workbench from
  /// AppState; this state deliberately does not depend on AppState.
  CharacterMergeRules? Function(String id)? resolveRules;

  CharacterMergeRules? get selectedRules {
    final id = _rulesId;
    if (id == null) return null;
    return resolveRules?.call(id);
  }

  // --- Run progress ----------------------------------------------------

  BatchStopReason? _stopReason;
  BatchStopReason? get stopReason => _stopReason;
  BatchTagMode? _runMode;
  BatchTagMode get runMode => _runMode ?? effectiveMode;

  bool _running = false;
  bool _cancelRequested = false;
  int _total = 0;
  int _completed = 0;
  int _changed = 0;
  int _failed = 0;
  String? _currentPath;
  String? _lastError;

  Future<void> get whenIdle {
    if (!_running) return Future.value();
    final done = Completer<void>();
    void changed() {
      if (!_running) {
        removeListener(changed);
        done.complete();
      }
    }

    addListener(changed);
    return done.future;
  }

  bool get running => _running;
  bool get cancelRequested => _cancelRequested;
  int get total => _total;
  int get completed => _completed;
  int get changed => _changed;
  int get failed => _failed;

  /// The image currently being interrogated, or null when idle.
  String? get currentPath => _currentPath;

  /// The most recent per-file error message of the current/last run.
  String? get lastError => _lastError;

  double? get progress => _total == 0 ? null : _completed / _total;

  Future<void> loadSettings() async {
    final modeName = await _settings.loadBatchTagMode();
    _mode = BatchTagMode.values.firstWhere(
      (e) => e.name == modeName,
      orElse: () => BatchTagMode.append,
    );
    _preservedTags = await _settings.loadBatchTagPreservedTags();
    _keepFirstN = await _settings.loadBatchTagKeepFirstN();
    _blacklist = await _settings.loadBatchTagBlacklist();
    _rulesId = await _settings.loadBatchTagRulesId();
    _evidenceThreshold = await _settings.loadBatchTagEvidenceThreshold();
    notifyListeners();
  }

  Future<void> setRulesId(String? value) async {
    if (value == _rulesId) return;
    _rulesId = value;
    notifyListeners();
    await _settings.saveBatchTagRulesId(value);
  }

  Future<void> setEvidenceThreshold(double value) async {
    final clamped = value.clamp(0.0, 1.0).toDouble();
    if (clamped == _evidenceThreshold) return;
    _evidenceThreshold = clamped;
    notifyListeners();
    await _settings.saveBatchTagEvidenceThreshold(clamped);
  }

  Future<void> setMode(BatchTagMode value) async {
    if (value == _mode) return;
    _mode = value;
    notifyListeners();
    await _settings.saveBatchTagMode(value.name);
  }

  Future<void> setPreservedTagsFromInput(String input) async {
    final tags = parseTagText(input);
    if (listEquals(tags, _preservedTags)) return;
    _preservedTags = tags;
    notifyListeners();
    await _settings.saveBatchTagPreservedTags(tags);
  }

  Future<void> setKeepFirstN(int value) async {
    final clamped = value < 0 ? 0 : value;
    if (clamped == _keepFirstN) return;
    _keepFirstN = clamped;
    notifyListeners();
    await _settings.saveBatchTagKeepFirstN(clamped);
  }

  Future<void> setBlacklistFromInput(String input) async {
    final tags = parseTagText(input);
    if (listEquals(tags, _blacklist)) return;
    _blacklist = tags;
    notifyListeners();
    await _settings.saveBatchTagBlacklist(tags);
  }

  /// The mode a run would actually use. Prose captions are described by a
  /// caption model rather than tagged, and neither of the two tag-only modes
  /// has a meaning there: compare mode diffs tag sets, and a character sheet
  /// is a rule set over tags. Both fall back to append instead of refusing —
  /// the persisted choice is kept for whenever a tag type is active again.
  BatchTagMode get effectiveMode {
    if (dataset.captionFormat != CaptionFormat.prose) return _mode;
    return _mode == BatchTagMode.overwrite ? _mode : BatchTagMode.append;
  }

  /// Whether this run writes a caption model's description instead of tags.
  bool get describing => dataset.captionFormat == CaptionFormat.prose;

  /// Whether the active caption type has a batch path at all. A JSON document
  /// cannot be rebuilt from a flat result — merging one in would comma-split
  /// the document and write the pieces back as a tag line — so it has none.
  /// The dialog renders its refusal from this and [run] enforces it, so the
  /// two cannot drift apart.
  bool get batchSupported => dataset.captionFormat != CaptionFormat.json;

  /// The config assembled from the persisted fields.
  BatchTagConfig get config => BatchTagConfig(
    mode: effectiveMode,
    preservedTags: _preservedTags,
    keepFirstN: _keepFirstN,
    blacklist: _blacklist,
    rules: selectedRules,
    evidenceThreshold: _evidenceThreshold,
  );

  /// Stops the run after the in-flight interrogation finishes. Files already
  /// rewritten stay rewritten (and undoable); the rest are left untouched.
  void requestCancel() {
    if (!_running || _cancelRequested) return;
    _cancelRequested = true;
    notifyListeners();
  }

  /// Interrogates and rewrites [files] sequentially. Returns false when a run
  /// or scan is already active, the editor cannot flush, [files] is empty,
  /// no model is selected, or the active caption type rules the run out.
  /// A failed flush or incompatible caption type leaves a [lastError].
  ///
  /// [operationLabel] is the localized undo-history label for this run. This
  /// state has no [AppLocalizations] of its own, so every other string a run
  /// can put in front of the user arrives the same way; the English defaults
  /// are for callers that have no context to translate with (tests).
  Future<bool> run({
    required List<File> files,
    required String operationLabel,
    String? emptyDescriptionMessage,
    String? unverifiedEmptyMessage,
    String sharedCaptionMessage = 'Multiple images share this caption.',
    String? saveFailedMessage,
    String? unsupportedFormatMessage,
    String? wrongModelMessage,
  }) async {
    if (_running ||
        dataset.isLoading ||
        files.isEmpty ||
        (mutationBusy?.call() ?? false)) {
      return false;
    }
    final model = ai.modelName;
    if (model == null) return false;
    // A background batch must not send the remaining images to a server
    // selected later, even if the change happens during the threshold probe.
    final serverUrl = ai.serverUrl;
    // The dialog shows the refusal for an unsupported caption type and never
    // offers a start button; this is the backstop.
    if (!batchSupported) {
      _lastError =
          unsupportedFormatMessage ??
          'the active caption type is JSON; batch tagging needs a '
              'tag-style or prose caption type';
      notifyListeners();
      return false;
    }
    // A scan invalidates this run even if it switches back to the same
    // extension. DatasetStore checks this guard again before the atomic rename.
    final generation = dataset.generation;
    final extension = dataset.captionExtension;
    final format = dataset.captionFormat;
    bool stale() => dataset.generation != generation;
    final parent = OperationContext.current;
    final writes = OperationContext(
      cancelled: stale,
      invalidReason: () => parent?.reason,
    );
    final describeRun = format == CaptionFormat.prose;
    // The model has to match the caption type in both directions: a booru
    // tagger's answer lands in a prose caption as sentences, and a caption
    // model's answer lands in a tag caption as one sentence that the next
    // parse shreds at its commas. Either way it is the corruption this run
    // exists to avoid — refuse instead. A server that reports no model
    // category (older AiApiServer) is trusted, same as the single-image path.
    if (ai.modelMismatches(wantCaption: describeRun)) {
      _lastError =
          wrongModelMessage ??
          (describeRun
              ? 'the selected model outputs tags, not sentences; pick a '
                    'natural-language caption model'
              : 'the selected model writes sentences, not tags; pick a '
                    'tagger model');
      notifyListeners();
      return false;
    }
    final runConfig = config;
    // A character-sheet run with no rule set has nothing to apply; failing
    // here beats rewriting every caption to the empty string.
    if (runConfig.mode == BatchTagMode.characterSheet &&
        runConfig.rules == null) {
      return false;
    }

    final ops = tagOps;
    Future<bool> execute() => _runBatch(
      files: files,
      operationLabel: operationLabel,
      model: model,
      serverUrl: serverUrl,
      format: format,
      extension: extension,
      stale: stale,
      writes: writes,
      runConfig: runConfig,
      sharedCaptionMessage: sharedCaptionMessage,
      saveFailedMessage: saveFailedMessage,
      emptyDescriptionMessage: emptyDescriptionMessage,
      unverifiedEmptyMessage: unverifiedEmptyMessage,
    );
    if (ops == null || runConfig.mode == BatchTagMode.recognizeOnly) {
      return execute();
    }
    return await ops.runExclusive(execute) ?? false;
  }

  Future<bool> _runBatch({
    required List<File> files,
    required String operationLabel,
    required String model,
    required String serverUrl,
    required CaptionFormat format,
    required String extension,
    required bool Function() stale,
    required OperationContext writes,
    required BatchTagConfig runConfig,
    required String sharedCaptionMessage,
    required String? saveFailedMessage,
    required String? emptyDescriptionMessage,
    required String? unverifiedEmptyMessage,
  }) async {
    final describeRun = format == CaptionFormat.prose;
    _stopReason = null;
    _runMode = runConfig.mode;
    _running = true;
    _cancelRequested = false;
    _total = files.length;
    _completed = 0;
    _changed = 0;
    _failed = 0;
    _lastError = null;
    notifyListeners();

    final recognizeOnly = runConfig.mode == BatchTagMode.recognizeOnly;
    final edits = <CaptionEdit>[];
    try {
      // Character-sheet mode needs a number for the ordinary threshold, because
      // it asks the server for tags *below* it and then draws the line itself.
      // Every other mode can leave it null and let the server decide.
      double? requestThreshold = ai.threshold;
      var mainThreshold = ai.threshold ?? kFallbackThreshold;
      if (runConfig.mode == BatchTagMode.characterSheet) {
        mainThreshold =
            ai.threshold ?? await _resolveModelThreshold(serverUrl, model);
        requestThreshold = runConfig.evidenceThreshold < mainThreshold
            ? runConfig.evidenceThreshold
            : mainThreshold;
      }

      if (stale() || _cancelRequested) return true;
      // Recognize-only never writes to disk, so pending editor changes are
      // not at risk and don't need flushing.
      if (!recognizeOnly && await beforeMutate?.call() == false) {
        _lastError = saveFailedMessage ?? 'Save failed';
        return false;
      }
      // Distinct images with a common stem have only one sidecar. Neither
      // prediction should silently win based on traversal order.
      final shared = <String>{};
      if (!recognizeOnly) {
        final seen = <String>{};
        for (final file in files) {
          final path = captionPathOf(file.path, extension);
          if (!seen.add(path)) shared.add(path);
        }
      }
      for (final file in files) {
        if (_cancelRequested || stale()) break;
        _currentPath = file.path;
        notifyListeners();
        try {
          final captionPath = captionPathOf(file.path, extension);
          if (shared.contains(captionPath)) {
            throw AiTaggerException('$sharedCaptionMessage $captionPath');
          }
          final resp = await _service.interrogateImageFile(
            serverUrl,
            file,
            models: [
              // Caption models have no threshold to filter by; sending the
              // tagger's would be meaningless at best.
              if (describeRun)
                AiModelRequest(modelName: model)
              else
                AiModelRequest.wd(
                  modelName: model,
                  threshold: requestThreshold,
                ),
            ],
          );
          if (stale()) break;
          if (describeRun) {
            final description = resp.description.trim();
            // Overwriting a caption with an empty answer would erase it, and
            // "appended nothing" is not a success either — report it as a
            // failed file and leave the caption alone.
            if (description.isEmpty) {
              throw AiTaggerException(
                emptyDescriptionMessage ?? 'The model returned no description.',
              );
            }
            final edit = await writes.run(
              () => dataset.store.withCaptionWriter(
                captionPath,
                () => _applyDescription(
                  file.path,
                  captionPath,
                  description,
                  runConfig,
                ),
              ),
            );
            if (edit != null) {
              edits.add(edit);
              dataset.queueCaptionWrite(
                edit.captionPath,
                edit.after,
                onCaptionsChanged,
              );
              _changed++;
            }
          } else if (recognizeOnly) {
            // Feed the single-image cache; [changed] counts cached results.
            ai.storeResult(file.path, resp);
            _changed++;
          } else {
            final edit = await writes.run(
              () => dataset.store.withCaptionWriter(
                captionPath,
                () => _applyToCaption(
                  file.path,
                  captionPath,
                  format,
                  _normalizePredictions(resp),
                  resp.hasVerifiedEmptyPredictionFor([model]) ||
                      resp.allTags.any((t) => t.trim().isNotEmpty),
                  unverifiedEmptyMessage,
                  runConfig,
                  mainThreshold,
                ),
              ),
            );
            if (edit != null) {
              edits.add(edit);
              dataset.queueCaptionWrite(
                edit.captionPath,
                edit.after,
                onCaptionsChanged,
              );
              _changed++;
            }
          }
        } catch (e) {
          if (stale()) break;
          _failed++;
          _lastError = e is AiTaggerException ? e.message : e.toString();
        }
        _completed++;
        notifyListeners();
      }
      // Even a partial (cancelled) recognize run is reviewable.
      if (!stale() && recognizeOnly && _changed > 0) ai.enterCompareMode();
    } finally {
      if (edits.isNotEmpty) {
        // A partial run still belongs in undo history, but its captions
        // must not be published into a different index or editor.
        final operation = TagOperation(label: operationLabel, edits: edits);
        tagOps?.pushOperation(operation);
        onOperation?.call(operation);
      }
      if (_completed < _total) {
        if (stale()) {
          _stopReason = BatchStopReason.rescanned;
        } else if (_cancelRequested) {
          _stopReason = BatchStopReason.cancelled;
        }
      }
      _running = false;
      _cancelRequested = false;
      _currentPath = null;
      notifyListeners();
      if (edits.isNotEmpty) dataset.publishCaptionWrites();
    }
    return true;
  }

  /// Writes a caption model's [description] into the prose caption file of
  /// [imagePath]; returns the resulting edit, or null when the caption did
  /// not change. A missing caption file counts as an empty one and is created
  /// on write.
  ///
  /// Overwrite replaces the whole caption — the tag-only "preserved tags" and
  /// keep-first-N settings have no counterpart here and are not consulted.
  /// Append adds the sentences the caption does not already carry: a re-run
  /// over a described dataset then changes nothing instead of writing the
  /// same paragraph twice.
  Future<CaptionEdit?> _applyDescription(
    String imagePath,
    String captionPath,
    String description,
    BatchTagConfig runConfig,
  ) async {
    final before = await dataset.store.readCaption(captionPath) ?? '';
    final current = parseSentenceText(before);
    final described = parseSentenceText(description);
    final List<String> next;
    if (runConfig.mode == BatchTagMode.overwrite) {
      next = described;
    } else {
      final seen = current.toSet();
      next = [...current, ...described.where(seen.add)];
    }
    // Compared as parsed sentences rather than as raw text, exactly like the
    // tag path's [listEquals] check. A caption file that differs from the
    // join only by a trailing newline or doubled spacing already says this;
    // rewriting it would report every such image as changed and push a
    // whole-dataset undo entry for a run that added nothing.
    if (listEquals(next, current)) return null;
    final after = joinCaptionText(next, format: CaptionFormat.prose);
    await dataset.store.writeCaption(captionPath, after);
    return CaptionEdit(
      imagePath: imagePath,
      captionPath: captionPath,
      before: before,
      after: after,
    );
  }

  /// Merges [predicted] into the caption file of [imagePath]; returns the
  /// resulting edit, or null when the caption did not change. A missing
  /// caption file counts as an empty one and is created on write.
  Future<CaptionEdit?> _applyToCaption(
    String imagePath,
    String captionPath,
    CaptionFormat format,
    List<ScoredTag> predicted,
    bool hasPredictionEvidence,
    String? unverifiedEmptyMessage,
    BatchTagConfig runConfig,
    double mainThreshold,
  ) async {
    final before = await dataset.store.readCaption(captionPath) ?? '';
    // An Anima Tag caption's natural-language tail describes the image, not
    // the tagger's output: it is held aside so the merge below never sees it
    // as a tag, and restored unchanged afterwards.
    final anima = format == CaptionFormat.animaTag;
    final split = anima
        ? splitAnimaParts(parseAnimaTagText(before))
        : (tags: parseTagText(before), nl: null);
    final current = split.tags;
    final rules = runConfig.rules;
    final next = runConfig.mode == BatchTagMode.characterSheet && rules != null
        ? applyMergeRules(
            current: current,
            predicted: predicted,
            rules: rules,
            threshold: mainThreshold,
            evidenceThreshold: runConfig.evidenceThreshold,
          )
        : mergeBatchTags(
            current: current,
            predicted: [for (final s in predicted) s.tag],
            config: runConfig,
          );
    if (next == null) return null;
    // A legacy server may report an empty list after a partial model load.
    // A real prediction filtered by user settings still has evidence.
    if (!hasPredictionEvidence &&
        predicted.isEmpty &&
        current.isNotEmpty &&
        !listEquals(current, next)) {
      throw AiTaggerException(
        unverifiedEmptyMessage ??
            'Unverified empty prediction. Caption unchanged.',
      );
    }
    final after = joinCaptionText([
      ...next,
      if (split.nl != null) '$animaNlPrefix${split.nl}',
    ], format: anima ? CaptionFormat.animaTag : CaptionFormat.tags);
    await dataset.store.writeCaption(captionPath, after);
    return CaptionEdit(
      imagePath: imagePath,
      captionPath: captionPath,
      before: before,
      after: after,
    );
  }

  /// The model's own default threshold, for the one mode that has to know
  /// where the line is. Falls back to [kFallbackThreshold] when the server
  /// cannot say — a wrong-but-typical line beats refusing to run.
  Future<double> _resolveModelThreshold(String serverUrl, String model) async {
    try {
      final params = await _service.getModelParams(serverUrl, model);
      return params.threshold ?? kFallbackThreshold;
    } catch (_) {
      return kFallbackThreshold;
    }
  }

  /// The WD-tagger convention, used only when neither the user nor the server
  /// names a threshold.
  static const double kFallbackThreshold = 0.35;

  /// Flattens a response into a normalized, scored tag list: cleaned with the
  /// AI state's normalization settings, de-duplicated keeping the best
  /// probability, sorted by probability descending, ignore list applied.
  List<ScoredTag> _normalizePredictions(AiInterrogateResponse resp) {
    final best = <String, double>{};
    for (final result in resp.results) {
      for (final t in result.tags) {
        final tag = AiTaggerService.normalizeTag(
          t.tag,
          underscoreStyle: ai.underscoreToSpaces
              ? TagUnderscoreStyle.toSpaces
              : TagUnderscoreStyle.keep,
          escapeParentheses: ai.escapeParentheses,
        );
        if (tag.isEmpty) continue;
        final prev = best[tag];
        if (prev == null || t.probability > prev) {
          best[tag] = t.probability;
        }
      }
    }
    final ignore = ai.ignoreTags.map((t) => t.toLowerCase()).toSet();
    final entries =
        best.entries
            .where((e) => !ignore.contains(e.key.toLowerCase()))
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in entries) (tag: e.key, probability: e.value)];
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }
}
