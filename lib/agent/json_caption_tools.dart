/// Inspects JSON caption schemas and registers the batch restructure and edit
/// tools. All three use the configured [CaptionFormat] for the given extension.
library;

import 'dart:convert';

import 'package:path/path.dart' as p;

import '../models/caption_type.dart';
import '../models/operation_context.dart';
import '../state/tag_ops.dart';
import '../utils/tag_text.dart';
import 'agent_tools.dart';
import 'dataset_tool_helpers.dart';
import 'json_caption_edit_tool.dart';
import 'json_caption_restructure_tool.dart';

/// How many key paths one inspect call reports. A caption document with more
/// distinct keys than this is not a caption schema any more.
const int _maxInspectKeys = 200;

/// How many per-image failures travel back in a result.
const int _failureSample = 5;

List<AgentTool> buildJsonCaptionTools(DatasetToolsDeps deps, TagOps tagOps) => [
  _inspectTool(deps),
  buildJsonCaptionRestructureTool(deps, tagOps),
  buildJsonCaptionEditTool(deps, tagOps),
];

// --- inspect_json_captions ----------------------------------------------

AgentTool _inspectTool(DatasetToolsDeps deps) => AgentTool(
  spec: const AgentToolSpec(
    name: 'inspect_json_captions',
    description:
        'Survey the shape of a JSON caption type across the dataset: which '
        'keys the documents carry, how many images have each, what kind of '
        'value it holds, how many tags live under it with a few examples, '
        'and which top-level key orders occur. This is what a restructure '
        'is planned from — read it before restructure_json_captions '
        'instead of paging through raw files with read_caption_file. Files '
        'that do not parse are counted and named, so a broken caption '
        'cannot hide behind a sampled read.',
    parametersSchema: {
      'type': 'object',
      'properties': {
        'extension': {
          'type': 'string',
          'description':
              'a configured caption type whose format is JSON (e.g. '
              '".json")',
        },
        'samples': {
          'type': 'integer',
          'description': 'example tag values per key (default 5, max 20)',
        },
        'include_tags': {
          'type': 'array',
          'items': {'type': 'string'},
        },
        'exclude_tags': {
          'type': 'array',
          'items': {'type': 'string'},
        },
        'name_query': {'type': 'string'},
      },
      'required': ['extension'],
    },
  ),
  handler: (args) async {
    final root = deps.rootDir();
    if (root == null) return toolError('no dataset directory is open');
    final types = deps.captionTypes();
    final requested = requireString(args, 'extension');
    final type = findCaptionType(types, requested);
    if (type == null) return toolError(unknownCaptionType(requested, types));
    if (type.format != CaptionFormat.json) {
      return toolError(
        '"${type.extension}" is configured as ${type.format.name}, not '
        'JSON; there is no document structure to inspect',
      );
    }
    final samples = optInt(args, 'samples', fallback: 5, min: 1, max: 20);
    final files = filterDatasetFiles(
      deps.dataset,
      include: optStringList(args, 'include_tags'),
      exclude: optStringList(args, 'exclude_tags'),
      untaggedOnly: false,
      nameQuery: optString(args, 'name_query')?.toLowerCase(),
    );

    final keys = <String, _KeyStats>{};
    final keyOrders = <String, int>{};
    final rootKinds = <String, int>{};
    final unparseable = <({String path, String error})>[];
    var withFile = 0;
    var missingFile = 0;

    for (final f in files) {
      if (OperationContext.stopped) break;
      final rel = p.relative(f.path, from: root);
      String? text;
      try {
        text = await deps.dataset.store.readCaption(
          captionVariantPath(f.path, type),
        );
      } catch (e) {
        unparseable.add((path: rel, error: 'cannot read: $e'));
        continue;
      }
      if (text == null || text.trim().isEmpty) {
        missingFile++;
        continue;
      }
      dynamic decoded;
      try {
        decoded = jsonDecode(text);
      } on FormatException catch (e) {
        unparseable.add((path: rel, error: 'not valid JSON — ${e.message}'));
        continue;
      }
      withFile++;
      rootKinds.update(_kindOf(decoded), (n) => n + 1, ifAbsent: () => 1);
      if (decoded is Map) {
        final order = decoded.keys.join(' | ');
        keyOrders.update(order, (n) => n + 1, ifAbsent: () => 1);
      }
      final seen = <String>{};
      _walkKeys(decoded, '', (path, value) {
        final stats = keys.putIfAbsent(path, _KeyStats.new);
        if (seen.add(path)) stats.images++;
        stats.kinds.add(_kindOf(value));
        for (final tag in jsonCaptionTags(value)) {
          stats.tags++;
          stats.tagCounts.update(tag, (n) => n + 1, ifAbsent: () => 1);
        }
      });
    }

    final ordered = keys.entries.toList()
      ..sort((a, b) => b.value.images.compareTo(a.value.images));
    final orders = keyOrders.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return toolOk({
      'scope': scopeLabel(deps.dataset),
      'extension': type.extension,
      'active': type.extension == deps.dataset.captionExtension,
      'images_scanned': files.length,
      'with_caption': withFile,
      'without_caption': missingFile,
      'unparseable': unparseable.length,
      if (unparseable.isNotEmpty) ...{
        'unparseable_examples': [
          for (final u in unparseable.take(_failureSample))
            {'path': u.path, 'error': u.error},
        ],
        'unparseable_truncated': unparseable.length > _failureSample,
      },
      'root_kinds': rootKinds,
      'key_orders': [
        for (final o in orders.take(5))
          {'keys': o.key.split(' | '), 'images': o.value},
      ],
      'key_orders_truncated': orders.length > 5,
      'keys': [
        for (final e in ordered.take(_maxInspectKeys))
          {
            'path': e.key,
            'images': e.value.images,
            'kinds': e.value.kinds.toList(),
            'tags': e.value.tags,
            'distinct_tags': e.value.tagCounts.length,
            'samples': e.value.topTags(samples),
          },
      ],
      'keys_truncated': ordered.length > _maxInspectKeys,
    });
  },
);

class _KeyStats {
  int images = 0;
  int tags = 0;
  final Set<String> kinds = {};
  final Map<String, int> tagCounts = {};

  List<String> topTags(int limit) {
    final entries = tagCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in entries.take(limit)) e.key];
  }
}

/// Reports every key of a decoded document to [visit] as a dotted path;
/// keys inside an array of objects get a `[]` segment (`chars[].name`), so
/// one path describes the whole array rather than one index per image.
/// Counts under a key cover its entire subtree — a nested key's tags are
/// counted again at its parent, which is what makes the parent's number
/// mean "everything under here".
void _walkKeys(
  dynamic node,
  String prefix,
  void Function(String path, dynamic value) visit,
) {
  if (node is Map) {
    node.forEach((key, value) {
      final path = prefix.isEmpty ? '$key' : '$prefix.$key';
      visit(path, value);
      _walkKeys(value, path, visit);
    });
  } else if (node is List) {
    for (final element in node) {
      if (element is Map || element is List) {
        _walkKeys(element, '$prefix[]', visit);
      }
    }
  }
}

String _kindOf(dynamic value) {
  if (value == null) return 'null';
  if (value is String) return 'string';
  if (value is bool) return 'bool';
  if (value is num) return 'number';
  if (value is Map) return 'object';
  if (value is List) {
    if (value.isEmpty) return 'array<empty>';
    final kinds = {for (final e in value) _kindOf(e)};
    return kinds.length == 1 ? 'array<${kinds.first}>' : 'array<mixed>';
  }
  return 'unknown';
}
