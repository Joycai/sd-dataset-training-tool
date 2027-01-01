/// Tool registry for the agent: spec + handler pairs and the dispatch layer.
///
/// Dispatch never throws — every failure (unknown tool, malformed JSON,
/// handler exception) becomes an error *result* that is reported back to the
/// model so it can correct itself, instead of aborting the agent loop.
library;

import 'dart:convert';

import '../models/llm_models.dart';
import '../models/operation_context.dart';
import 'context_budget.dart';

export '../models/llm_models.dart' show AgentToolSpec;

class AgentToolResult {
  const AgentToolResult(
    this.text, {
    this.isError = false,
    this.extraParts = const [],
    this.pinned = false,
  });

  /// The text returned to the model (usually compact JSON).
  final String text;

  final bool isError;

  /// Images attached to the result (`view_image`); empty for text tools.
  final List<ChatContentPart> extraParts;

  /// Marks a result the model is expected to keep working from verbatim
  /// (`read_captions`), so history compaction folds it last rather than
  /// first. See [ChatMessage.pinned].
  final bool pinned;
}

AgentToolResult toolOk(
  Map<String, dynamic> json, {
  List<ChatContentPart> extraParts = const [],
  bool pinned = false,
}) => AgentToolResult(jsonEncode(json), extraParts: extraParts, pinned: pinned);

AgentToolResult toolError(String message) =>
    AgentToolResult(jsonEncode({'error': message}), isError: true);

typedef AgentToolHandler =
    Future<AgentToolResult> Function(Map<String, dynamic> args);

/// What state write approval must snapshot before and after the user approves
/// a write tool call.
enum WriteGuardScope {
  /// Only guards dataset scope identity, root directory, and active caption
  /// extension (no caption files are read). Use for write tools that do not
  /// mutate caption files (tag library, image preprocessing).
  none,

  /// Guards dataset scope identity plus the affected caption files on disk.
  captions,

  /// Guard the actual history entry, including non-active caption types.
  captionUndo,

  /// Guard the recorded recovery units and output directory.
  imageUndo,
}

/// What state write approval must snapshot before and after the user approves
/// a write tool call.
class WriteGuard {
  const WriteGuard._(this.scope)
    : singleImageArg = null,
      extensionArgs = const [];
  const WriteGuard.none() : this._(WriteGuardScope.none);
  const WriteGuard.captionUndo() : this._(WriteGuardScope.captionUndo);
  const WriteGuard.imageUndo() : this._(WriteGuardScope.imageUndo);

  const WriteGuard.captions({
    this.singleImageArg,
    this.extensionArgs = const [],
  }) : scope = WriteGuardScope.captions;

  final WriteGuardScope scope;
  final String? singleImageArg;
  final List<String> extensionArgs;

  bool get checksCaptions =>
      scope == WriteGuardScope.captions || scope == WriteGuardScope.captionUndo;
}

class AgentTool {
  const AgentTool({
    required this.spec,
    required this.handler,
    this.isWrite = false,
    this.writeGuard = const WriteGuard.captions(),
    this.confirmWhen,
  });

  final AgentToolSpec spec;
  final AgentToolHandler handler;

  /// Write tools mutate state; the session may gate them behind a user
  /// confirmation.
  final bool isWrite;

  /// What approval confirmation checks for drift while waiting on the user.
  final WriteGuard writeGuard;

  /// For a tool where only *some* calls destroy something: given the decoded
  /// arguments, whether this particular call needs the user's confirmation.
  /// Null means every call does.
  ///
  /// Without this a tool that merges a destructive action with harmless ones
  /// has to be gated as a whole, and renaming a group would prompt as loudly
  /// as deleting one — which is how confirmation fatigue starts, and how a
  /// user ends up clicking through the one prompt that mattered.
  final bool Function(Map<String, dynamic> args)? confirmWhen;

  /// Whether [argumentsJson] describes a call the user has to approve.
  ///
  /// Arguments that do not parse count as needing confirmation: dispatch
  /// rejects them a moment later anyway, and guessing "harmless" about a call
  /// nobody can read is the wrong way to be wrong.
  bool needsConfirmation(String argumentsJson) {
    if (!isWrite) return false;
    final predicate = confirmWhen;
    if (predicate == null) return true;
    try {
      final decoded = argumentsJson.trim().isEmpty
          ? <String, dynamic>{}
          : jsonDecode(argumentsJson);
      if (decoded is! Map<String, dynamic>) return true;
      return predicate(decoded);
    } on FormatException {
      return true;
    }
  }
}

class ToolRegistry {
  ToolRegistry(List<AgentTool> tools)
    : _byName = {for (final t in tools) t.spec.name: t};

  final Map<String, AgentTool> _byName;

  List<AgentToolSpec> get specs => [for (final t in _byName.values) t.spec];

  AgentTool? find(String name) => _byName[name];

  /// Estimated tokens the tool schemas occupy in *every* request.
  ///
  /// The registry is re-sent whole on each turn, so this is a fixed toll on
  /// the context window — currently a few thousand tokens, which is a quarter
  /// of a 32K window. [ContextBudget] has no other way to see it: it only
  /// walks the history, so without this the budget over-estimates the room
  /// left by exactly this much and compaction fires far too late.
  ///
  /// Computed once: the registry is immutable, and the estimate walks every
  /// schema.
  late final int schemaTokens = _byName.values.fold(0, (sum, tool) {
    // Mirrors the wire shape the clients build (name + description +
    // parameters, wrapped per provider); the wrapper is a handful of tokens
    // per tool, which the +8 covers.
    final payload = jsonEncode({
      'name': tool.spec.name,
      'description': tool.spec.description,
      'parameters': tool.spec.parametersSchema,
    });
    return sum + ContextBudget.estimateText(payload) + 8;
  });

  /// Parses [argumentsJson] and runs the tool. Returns an error result on
  /// unknown tool / malformed arguments / handler exception.
  Future<AgentToolResult> dispatch(String name, String argumentsJson) async {
    final tool = _byName[name];
    if (tool == null) {
      return toolError(
        'unknown tool "$name"; available: '
        '${_byName.keys.join(', ')}',
      );
    }
    final Map<String, dynamic> args;
    try {
      final decoded = argumentsJson.trim().isEmpty
          ? <String, dynamic>{}
          : jsonDecode(argumentsJson);
      if (decoded is! Map<String, dynamic>) {
        return toolError('arguments must be a JSON object');
      }
      args = decoded;
    } on FormatException catch (e) {
      return toolError('invalid JSON arguments: ${e.message}');
    }
    try {
      OperationContext.check();
      return await tool.handler(args);
    } on ToolArgError catch (e) {
      return toolError(e.message);
    } catch (e) {
      return toolError('tool failed: $e');
    }
  }
}

/// Thrown by argument readers on invalid input; dispatch converts it into an
/// error result for the model.
class ToolArgError implements Exception {
  ToolArgError(this.message);

  final String message;

  @override
  String toString() => message;
}

// --- Argument readers ---------------------------------------------------

String requireString(Map<String, dynamic> args, String key) {
  final v = args[key];
  if (v is String && v.trim().isNotEmpty) return v.trim();
  throw ToolArgError('missing or empty required string parameter "$key"');
}

String? optString(Map<String, dynamic> args, String key) {
  final v = args[key];
  if (v == null) return null;
  if (v is String) return v.trim().isEmpty ? null : v.trim();
  throw ToolArgError('parameter "$key" must be a string');
}

bool optBool(Map<String, dynamic> args, String key, {bool fallback = false}) {
  final v = args[key];
  if (v == null) return fallback;
  if (v is bool) return v;
  throw ToolArgError('parameter "$key" must be a boolean');
}

int optInt(
  Map<String, dynamic> args,
  String key, {
  required int fallback,
  int? min,
  int? max,
}) {
  final v = args[key];
  int out;
  if (v == null) {
    out = fallback;
  } else if (v is num) {
    out = v.toInt();
  } else {
    throw ToolArgError('parameter "$key" must be an integer');
  }
  if (min != null && out < min) out = min;
  if (max != null && out > max) out = max;
  return out;
}

List<String> optStringList(
  Map<String, dynamic> args,
  String key, {
  int? maxLength,
}) {
  final v = args[key];
  if (v == null) return const [];
  if (v is! List || v.any((e) => e is! String)) {
    throw ToolArgError('parameter "$key" must be an array of strings');
  }
  final list = v.cast<String>().map((e) => e.trim()).where((e) => e.isNotEmpty);
  final out = list.toList();
  if (maxLength != null && out.length > maxLength) {
    throw ToolArgError('parameter "$key" accepts at most $maxLength items');
  }
  return out;
}

List<String> requireStringList(
  Map<String, dynamic> args,
  String key, {
  int? maxLength,
}) {
  final out = optStringList(args, key, maxLength: maxLength);
  if (out.isEmpty) {
    throw ToolArgError('missing required array parameter "$key"');
  }
  return out;
}
