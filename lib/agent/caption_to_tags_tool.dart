import 'dart:convert';

import 'package:path/path.dart' as p;

import '../models/caption_type.dart';
import '../models/operation_context.dart';
import '../state/tag_ops.dart';
import '../utils/tag_text.dart';
import 'agent_tools.dart';
import 'dataset_tool_helpers.dart';

/// Converts JSON or tag-list captions to WD14 or Anima Tag in one batch.
///
/// The tag-level batch tools ([TagOps]) can only ever touch the *active*
/// caption type, so generating one type from another used to mean looping
/// write_caption_file once per image. Every rule such a conversion applies
/// (drop these tags, strip an `@`, escape parentheses, put the trigger word
/// first) is a dataset-wide rule, not a per-image judgement, which made that
/// loop pure waste: the model decided the rules once and then paid an LLM
/// round trip per image to apply them.
AgentTool buildConvertCaptionsToTagsTool(
  DatasetToolsDeps deps,
  TagOps tagOps,
) => AgentTool(
  isWrite: true,
  writeGuard: const WriteGuard.captions(
    extensionArgs: ['source_extension', 'target_extension'],
  ),
  spec: const AgentToolSpec(
    name: 'convert_captions_to_tags',
    description:
        'Convert MANY captions into a tag-list caption type in one call '
        '— WD14 tags ⇄ Anima Tag, and JSON → either. This is the way '
        'back from a JSON caption type to plain tags, e.g. to train a '
        'LoRA on a dataset captioned as Anima JSON: give "fields" and '
        'the document is flattened into a tag line in that key order. '
        'Always prefer '
        'this over looping write_caption_file, which costs a round '
        'trip per image to apply rules you already decided once. You '
        'give the rules once: remove tags, rename tags, normalise '
        'spelling, order by priority, prepend a trigger word. Nothing '
        'is invented — every output tag comes from the source or from '
        'prepend. A JSON source\'s prose field goes in nl_field, or its '
        'sentence is comma-split into bogus tags. An Anima Tag '
        'source\'s trailing sentence is carried '
        'over when the target is Anima Tag too, and dropped (and '
        'counted in the result) when the target is plain tags. The '
        'result reports each removed and renamed tag with how many '
        'captions it came out of, so the whole conversion can be '
        'audited from one answer. The target may be the active type. '
        'Images that already have a non-empty target file are skipped '
        'unless overwrite is set. Undoable as one operation.',
    parametersSchema: {
      'type': 'object',
      'properties': {
        'source_extension': {
          'type': 'string',
          'description':
              'the caption type to read: a tag-list one (e.g. ".atxt") or '
              'a JSON one (e.g. ".json")',
        },
        'fields': {
          'type': 'array',
          'items': {'type': 'string'},
          'description':
              'JSON sources only: top-level keys in the order their tags '
              'should appear in the tag line (e.g. ["quality", "count", '
              '"character", "artist", "appearance", "tags", '
              '"environment"]). Keys you leave out still contribute their '
              'tags, appended at the end, and the result names them — a '
              'tag is never dropped for going unlisted. Plan the list from '
              'inspect_json_captions.',
        },
        'nl_field': {
          'type': 'string',
          'description':
              'JSON sources only: the key holding a natural-language '
              'sentence rather than tags. It becomes the Anima Tag tail '
              'when the target is Anima Tag, and is dropped (and counted) '
              'when the target is plain tags. Without it that sentence is '
              'comma-split and written out as tags.',
        },
        'skip_fields': {
          'type': 'array',
          'items': {'type': 'string'},
          'description':
              'JSON sources only: keys to ignore completely, at any depth. '
              'Their tags are dropped and counted.',
        },
        'target_extension': {
          'type': 'string',
          'description':
              'the tag-list caption type to write (e.g. ".txt"); may '
              'be the active type, but not the source',
        },
        'remove': {
          'type': 'array',
          'items': {'type': 'string'},
          'description':
              'tags to remove entirely (quality, rating, year, meta…); '
              'matching folds case and underscore/space style. Same '
              'rule as edit_captions "remove".',
        },
        'rename': {
          'type': 'object',
          'description':
              'tag → replacement tag, e.g. mapping "@wlop" to "wlop". '
              'Matching folds case and underscore/space style. Use '
              'remove to delete a tag, not a rename to an empty '
              'string. Same rule as edit_captions "rename".',
        },
        'spacing': {
          'type': 'string',
          'description':
              '"spaces" rewrites long_hair to "long hair", '
              '"underscores" the other way; omit to keep each tag\'s '
              'own spelling. One style for the whole dataset is what '
              'training scripts expect.',
        },
        'parentheses': {
          'type': 'string',
          'description':
              '"escape" writes danbooru variants as '
              'hatsune miku \\(racing\\) — required for plain-text '
              'captions, where bare parentheses are prompt attention '
              'syntax; "plain" strips the backslashes; omit to leave '
              'them as they are',
        },
        'priority': {
          'type': 'array',
          'items': {'type': 'string'},
          'description':
              'tags in the order they should appear; every tag not '
              'named keeps its relative position after them. Same '
              'semantics as sort_captions_everywhere.',
        },
        'prepend': {
          'type': 'array',
          'items': {'type': 'string'},
          'description':
              'tags to put at the very front of every caption, in this '
              'order — the LoRA trigger word. A caption that already '
              'has one gets it MOVED there, not duplicated — which is '
              'why this is not edit_captions "add".',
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
        'overwrite': {
          'type': 'boolean',
          'description':
              'false (default): skip images that already have a '
              'non-empty target file; true: rebuild them too',
        },
      },
      'required': ['source_extension', 'target_extension'],
    },
  ),
  handler: guardBusyExclusive(tagOps, (args) async {
    final root = deps.rootDir();
    if (root == null) return toolError('no dataset directory is open');
    final types = deps.captionTypes();
    final d = deps.dataset;

    final source = findCaptionType(
      types,
      requireString(args, 'source_extension'),
    );
    if (source == null) {
      return toolError(
        unknownCaptionType(requireString(args, 'source_extension'), types),
      );
    }
    final target = findCaptionType(
      types,
      requireString(args, 'target_extension'),
    );
    if (target == null) {
      return toolError(
        unknownCaptionType(requireString(args, 'target_extension'), types),
      );
    }
    if (!target.format.isTagList) {
      return toolError(
        'the target must be a tag-list caption type (WD14 tags or Anima '
        'Tag); "${target.extension}" is ${target.format.name}'
        '${target.format == CaptionFormat.json ? ' — use '
                  'convert_captions_to_json to go the other way, or '
                  'restructure_json_captions to reshape JSON in place' : ''}',
      );
    }
    final jsonSource = source.format == CaptionFormat.json;
    if (!source.format.isTagList && !jsonSource) {
      return toolError(
        'the source must be a tag-list or JSON caption type; '
        '"${source.extension}" is ${source.format.name}',
      );
    }
    // The three JSON-only knobs are refused for a tag-list source rather
    // than ignored: a model that passed them believes something about this
    // call that is not true.
    final fieldOrder = optStringList(args, 'fields', maxLength: 100);
    final nlField = optString(args, 'nl_field');
    final skipFields = optStringList(
      args,
      'skip_fields',
      maxLength: 100,
    ).toSet();
    if (!jsonSource &&
        (fieldOrder.isNotEmpty || nlField != null || skipFields.isNotEmpty)) {
      return toolError(
        'fields / nl_field / skip_fields only apply to a JSON source; '
        '"${source.extension}" is ${source.format.name}',
      );
    }
    if (nlField != null && skipFields.contains(nlField)) {
      return toolError('nl_field "$nlField" is also in skip_fields');
    }
    if (source.extension == target.extension) {
      return toolError(
        'source and target are the same caption type '
        '("${source.extension}"); to rewrite a type in place use the '
        'tag tools on the active type instead',
      );
    }

    // Every rule is validated before a single file is touched: a bad
    // rule must fail the whole call, never image #57 of a sweep.
    final spacing = optString(args, 'spacing')?.toLowerCase();
    if (spacing != null && spacing != 'spaces' && spacing != 'underscores') {
      return toolError('"spacing" must be "spaces" or "underscores"');
    }
    final parens = optString(args, 'parentheses')?.toLowerCase();
    if (parens != null && parens != 'escape' && parens != 'plain') {
      return toolError('"parentheses" must be "escape" or "plain"');
    }

    final drop = {
      for (final tag in optStringList(args, 'remove', maxLength: 500))
        tagLookupKey(tag),
    };
    final rawRename = args['rename'] ?? const <String, dynamic>{};
    if (rawRename is! Map) {
      return toolError(
        '"rename" must be an object mapping tags to replacement tags',
      );
    }
    final rename = <String, String>{};
    for (final entry in rawRename.entries) {
      final from = entry.key;
      final to = entry.value;
      if (from is! String || to is! String) {
        return toolError('"rename" must map tag strings to tag strings');
      }
      if (to.trim().isEmpty) {
        return toolError('rename: "$from" → "" — use remove to delete a tag');
      }
      rename[tagLookupKey(from)] = to.trim();
    }
    final priority = <String, int>{};
    for (final (i, tag) in optStringList(
      args,
      'priority',
      maxLength: 500,
    ).indexed) {
      priority.putIfAbsent(tagLookupKey(tag), () => i);
    }
    final prepend = optStringList(args, 'prepend', maxLength: 20);

    /// The whole per-tag rewrite, in the one order that composes: undo
    /// any existing escaping first so spacing sees plain text, then the
    /// spelling style, then escaping last so nothing re-escapes a
    /// backslash it just wrote.
    String respell(String tag) {
      var out = unescapeTagParens(tag);
      if (spacing == 'spaces') out = out.replaceAll('_', ' ');
      if (spacing == 'underscores') {
        out = out.trim().replaceAll(RegExp(r'\s+'), '_');
      }
      if (parens == 'escape') {
        out = out.replaceAll('(', r'\(').replaceAll(')', r'\)');
      }
      return out;
    }

    final files = filterDatasetFiles(
      d,
      include: optStringList(args, 'include_tags'),
      exclude: optStringList(args, 'exclude_tags'),
      untaggedOnly: false,
      nameQuery: optString(args, 'name_query')?.toLowerCase(),
    );
    final overwrite = optBool(args, 'overwrite');
    final activeTarget = target.extension == d.captionExtension;
    // The editor's pending edits would otherwise be written over this
    // sweep's result a moment later — the same flush every TagOps
    // mutation does.
    if (activeTarget) await tagOps.beforeMutate?.call();

    var written = 0;
    var unchanged = 0;
    var skippedExisting = 0;
    var skippedUncaptioned = 0;
    var droppedDescriptions = 0;
    var carriedDescriptions = 0;
    final dropped = <String, int>{};
    final renamed = <String, int>{};
    final failures = <({String path, String error})>[];
    final edits = <CaptionEdit>[];
    // JSON sources only: keys whose tags came along without being placed,
    // and how many tags skip_fields swallowed. Both are reported so a field
    // order that missed something is visible instead of silent.
    final unlistedKeys = <String>{};
    var skippedFieldTags = 0;

    for (final f in files) {
      if (OperationContext.stopped) break;
      final rel = p.relative(f.path, from: root);

      ({List<String> tags, String? nl}) split;
      var skippedHere = 0;
      if (jsonSource) {
        // Always from disk, even when the JSON type is the active one: the
        // tag index's view of a JSON caption is a deduped flat list with no
        // key order and no prose field — exactly what fields and nl_field
        // exist to preserve.
        String text;
        try {
          text =
              await d.store.readCaption(captionVariantPath(f.path, source)) ??
              '';
        } catch (e) {
          failures.add((path: rel, error: 'cannot read source: $e'));
          continue;
        }
        if (text.trim().isEmpty) {
          skippedUncaptioned++;
          continue;
        }
        dynamic decoded;
        try {
          decoded = jsonDecode(text);
        } on FormatException catch (e) {
          failures.add((
            path: rel,
            error: 'source is not valid JSON — ${e.message}',
          ));
          continue;
        }
        final flat = flattenJsonCaption(
          decoded,
          fields: fieldOrder,
          nlField: nlField,
          skipFields: skipFields,
        );
        unlistedKeys.addAll(flat.unlisted);
        skippedHere = flat.skipped;
        split = (tags: flat.tags, nl: flat.nl);
      } else {
        List<String> parts;
        if (source.extension == d.captionExtension) {
          parts = d.tagsOf(f.path);
        } else {
          try {
            final text = await d.store.readCaption(
              captionVariantPath(f.path, source),
            );
            parts = text == null
                ? const []
                : parseCaptionText(text, format: source.format);
          } catch (e) {
            failures.add((path: rel, error: 'cannot read source: $e'));
            continue;
          }
        }
        split = source.format == CaptionFormat.animaTag
            ? splitAnimaParts(parts)
            : (tags: parts, nl: null);
      }
      if (split.tags.isEmpty && split.nl == null) {
        skippedUncaptioned++;
        continue;
      }
      // A description only survives into a format that has somewhere to
      // put it. Losing it is legitimate here — it is what "convert to
      // WD14" means — but it is never silent.
      final nl = target.format == CaptionFormat.animaTag ? split.nl : null;

      // Count a rule once per written caption, even if several JSON fields
      // contained the same tag.
      final droppedHere = <String>{};
      final renamedHere = <String>{};
      final kept = <String>[];
      for (final tag in split.tags) {
        final key = tagLookupKey(tag);
        if (drop.contains(key)) {
          droppedHere.add(tag);
          continue;
        }
        final replacement = rename[key];
        if (replacement != null && replacement != tag) renamedHere.add(tag);
        kept.add(respell(replacement ?? tag));
      }

      // Sort, then hoist the trigger words — a prepended tag that the
      // caption already carried must end up in front exactly once, not
      // once in its priority bucket and once at the head.
      final ordered = priority.isEmpty ? kept : _byPriority(kept, priority);
      final head = [for (final tag in prepend) respell(tag)];
      final headKeys = {for (final tag in head) tagLookupKey(tag)};
      final seen = <String>{};
      final finalTags = [
        for (final tag in [
          ...head,
          ...ordered.where((t) => !headKeys.contains(tagLookupKey(t))),
        ])
          if (seen.add(tagLookupKey(tag))) tag,
      ];

      final text = joinCaptionText([
        ...finalTags,
        if (nl != null) '$animaNlPrefix$nl',
      ], format: target.format);

      final targetPath = captionVariantPath(f.path, target);
      var before = '';
      try {
        final existing = await d.store.readCaption(targetPath);
        if (existing != null) {
          before = existing;
          if (!overwrite && before.trim().isNotEmpty) {
            skippedExisting++;
            continue;
          }
        }
      } catch (e) {
        failures.add((path: rel, error: 'cannot read target: $e'));
        continue;
      }
      if (text == before) {
        unchanged++;
        continue;
      }
      try {
        await d.store.writeCaption(targetPath, text);
      } catch (e) {
        failures.add((path: rel, error: 'cannot write: $e'));
        continue;
      }
      written++;
      skippedFieldTags += skippedHere;
      if (split.nl != null) {
        nl == null ? droppedDescriptions++ : carriedDescriptions++;
      }
      for (final tag in droppedHere) {
        dropped[tag] = (dropped[tag] ?? 0) + 1;
      }
      for (final tag in renamedHere) {
        renamed[tag] = (renamed[tag] ?? 0) + 1;
      }
      edits.add(
        CaptionEdit(
          imagePath: f.path,
          captionPath: targetPath,
          before: before,
          after: text,
        ),
      );
    }

    if (edits.isNotEmpty) {
      tagOps.pushOperation(
        TagOperation(
          label: 'AI: convert ${edits.length} captions to ${target.extension}',
          edits: edits,
        ),
        // Writing the active type behind the dataset's back would leave
        // the gallery, the tag index and the open editor showing the
        // pre-conversion text.
        syncActiveCaptions: activeTarget,
      );
    }

    const sample = 5;
    if (written == 0 && failures.isNotEmpty) {
      return toolError(
        'nothing was written: ${failures.length} image(s) failed — '
        '${failures.take(sample).map((f) => '${f.path}: ${f.error}').join('; ')}'
        '${failures.length > sample ? '; …' : ''}',
      );
    }
    return toolOk({
      'scope': scopeLabel(d),
      'source_extension': source.extension,
      'target_extension': target.extension,
      'written': written,
      'unchanged': unchanged,
      'skipped_existing': skippedExisting,
      'skipped_uncaptioned': skippedUncaptioned,
      if (carriedDescriptions > 0) 'descriptions_carried': carriedDescriptions,
      if (droppedDescriptions > 0) 'descriptions_dropped': droppedDescriptions,
      // Keyed by the tag as it was spelled in the source, so an entry
      // that never fired is visible by its absence — a remove rule with
      // no count matched nothing and probably names a tag that is not
      // there.
      'removed_tags': topTagCounts(dropped),
      'renamed_tags': topTagCounts(renamed),
      if (unlistedKeys.isNotEmpty) 'unlisted_keys_seen': unlistedKeys.toList(),
      if (skippedFieldTags > 0) 'tags_skipped_by_field': skippedFieldTags,
      if (failures.isNotEmpty) ...{
        'failed_images': failures.length,
        'failures': [
          for (final f in failures.take(sample))
            {'path': f.path, 'error': f.error},
        ],
        'failures_truncated': failures.length > sample,
      },
    });
  }),
);

/// Buckets [tags] by [priority] (folded key → rank), leaving tags it does not
/// name in their relative order at the end. The same rule
/// `sort_captions_everywhere` applies, so a priority list means one thing
/// across the app.
List<String> _byPriority(List<String> tags, Map<String, int> priority) {
  final buckets = <int, List<String>>{};
  final rest = <String>[];
  for (final tag in tags) {
    final rank = priority[tagLookupKey(tag)];
    if (rank == null) {
      rest.add(tag);
    } else {
      (buckets[rank] ??= []).add(tag);
    }
  }
  final ranks = buckets.keys.toList()..sort();
  return [for (final rank in ranks) ...buckets[rank]!, ...rest];
}
