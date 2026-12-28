import 'dart:convert';

import 'package:path/path.dart' as p;

import '../models/caption_type.dart';
import '../models/operation_context.dart';
import '../state/tag_ops.dart';
import '../utils/tag_text.dart';
import 'agent_tools.dart';
import 'dataset_tool_helpers.dart';

/// Converts WD14 or Anima Tag captions to a declared JSON schema in one batch.
AgentTool buildConvertCaptionsToJsonTool(
  DatasetToolsDeps deps,
  TagOps tagOps,
) => AgentTool(
  isWrite: true,
  writeGuard: const WriteGuard.captions(
    extensionArgs: ['source_extension', 'target_extension'],
  ),
  spec: const AgentToolSpec(
    name: 'convert_captions_to_json',
    description:
        'Convert MANY tag captions into a structured JSON caption type '
        'in one call — always prefer this over looping '
        'write_caption_file. You describe the JSON shape once (the '
        'ordered fields, fixed values, and a tag→field assignment) and '
        'the tool assembles each image\'s JSON itself, so the output is '
        'always valid JSON, keeps the field order, and can neither lose '
        'nor invent a tag. Caption-style backslash escapes (\\( \\)) '
        'are stripped from tag values — JSON carries plain parentheses. '
        'Tags not named in assign go to unassigned_field, and the '
        'result lists the distinct tags that took that route so you can '
        'audit the assignment. An Anima Tag source works too: set '
        'nl_field to carry each caption\'s trailing sentence into that '
        'JSON field, or leave it unset and the result reports how many '
        'descriptions were dropped. Images that already have a '
        'non-empty target file are skipped unless overwrite is set. '
        'Undoable as one operation.',
    parametersSchema: {
      'type': 'object',
      'properties': {
        'source_extension': {
          'type': 'string',
          'description':
              'the tag-list caption type to read — WD14 tags or Anima '
              'Tag (e.g. ".txt")',
        },
        'target_extension': {
          'type': 'string',
          'description':
              'a configured caption type whose format is JSON (e.g. '
              '".json"); must not be the active type',
        },
        'nl_field': {
          'type': 'string',
          'description':
              'Anima Tag sources only: the declared "string" field that '
              'receives each caption\'s trailing natural-language '
              'sentence (e.g. "nl"). Images without one get "". Leave '
              'it unset to drop the descriptions instead. This field '
              'cannot receive tags through assign.',
        },
        'fields': {
          'type': 'array',
          'items': {
            'type': 'object',
            'properties': {
              'name': {'type': 'string'},
              'kind': {
                'type': 'string',
                'enum': ['string', 'array'],
              },
            },
            'required': ['name', 'kind'],
          },
          'description':
              'the JSON fields in output order; a "string" field takes '
              'at most one tag per image (empty string when none), an '
              '"array" field any number',
        },
        'constants': {
          'type': 'object',
          'description':
              'field name → fixed JSON value written verbatim for '
              'every image (e.g. {"quality": [""], "artist": "", '
              '"nl": ""}); such a field takes no tags. Only names '
              'declared in "fields" belong here — any other key is '
              'dropped and listed back as ignored_constants.',
        },
        'assign': {
          'type': 'object',
          'description':
              'tag → field name; matching folds case and '
              'underscore/space style. Build it from get_tag_stats so '
              'every tag of the dataset is considered.',
        },
        'unassigned_field': {
          'type': 'string',
          'description':
              'the array field that receives tags not named in assign '
              '(the catch-all, e.g. "tags")',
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
      'required': [
        'source_extension',
        'target_extension',
        'fields',
        'unassigned_field',
      ],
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
    if (!source.format.isTagList) {
      return toolError(
        'the source must be a tag-list caption type (WD14 tags or Anima '
        'Tag); "${source.extension}" is ${source.format.name}',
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
    if (target.format != CaptionFormat.json) {
      return toolError(
        'the target\'s configured format is ${target.format.name}, not '
        'JSON — the user sets a caption type\'s format in the caption '
        'type settings',
      );
    }
    if (target.extension == d.captionExtension) {
      return toolError(
        'the target is the active caption type; this converter only '
        'writes non-active types — the user would have to switch the '
        'active type first',
      );
    }

    // The JSON shape: field order, kinds, fixed values, tag routing. All
    // of it is validated up front — a bad shape must fail the whole call,
    // never image #57 of a sweep.
    final rawFields = args['fields'];
    if (rawFields is! List || rawFields.isEmpty) {
      return toolError('missing required array parameter "fields"');
    }
    final fieldKinds = <String, String>{};
    for (final f in rawFields) {
      if (f is! Map) {
        return toolError(
          'every "fields" entry must be an object with "name" and "kind"',
        );
      }
      final name = f['name'];
      final kind = f['kind'];
      if (name is! String || name.trim().isEmpty) {
        return toolError('every "fields" entry needs a non-empty "name"');
      }
      if (kind != 'string' && kind != 'array') {
        return toolError('field "$name": "kind" must be "string" or "array"');
      }
      if (fieldKinds.containsKey(name)) {
        return toolError('duplicate field "$name"');
      }
      fieldKinds[name] = kind;
    }

    final rawConstants = args['constants'] ?? const <String, dynamic>{};
    if (rawConstants is! Map) {
      return toolError(
        '"constants" must be an object mapping field names to values',
      );
    }
    final constants = <String, dynamic>{};
    // A free-form object invites the model to slip in a key that explains
    // itself ("reason", "note"). Failing the call over one would throw away
    // an assignment covering the dataset's whole tag vocabulary, so an
    // undeclared key is dropped and reported instead: a mistyped field name
    // then surfaces as an empty field plus "ignored_constants", not as a
    // lost sweep the model has to re-emit in full.
    final ignoredConstants = <String>[];
    for (final entry in rawConstants.entries) {
      final name = entry.key;
      if (name is! String || !fieldKinds.containsKey(name)) {
        ignoredConstants.add('${entry.key}');
        continue;
      }
      constants[name] = entry.value;
    }

    final unassignedField = requireString(args, 'unassigned_field');
    if (!fieldKinds.containsKey(unassignedField)) {
      return toolError(
        'unassigned_field "$unassignedField" is not a declared field',
      );
    }
    if (fieldKinds[unassignedField] != 'array') {
      return toolError(
        'unassigned_field "$unassignedField" must be an "array" field',
      );
    }
    if (constants.containsKey(unassignedField)) {
      return toolError(
        'unassigned_field "$unassignedField" cannot also be a constant',
      );
    }

    // The Anima Tag tail is per-image prose, so it can only travel into a
    // string field of its own — not a constant (which is one value for the
    // whole dataset) and not the tag catch-all.
    final nlField = optString(args, 'nl_field');
    if (nlField != null) {
      if (source.format != CaptionFormat.animaTag) {
        return toolError(
          'nl_field only applies to an Anima Tag source; '
          '"${source.extension}" is ${source.format.name} and carries no '
          'natural-language part',
        );
      }
      if (!fieldKinds.containsKey(nlField)) {
        return toolError('nl_field "$nlField" is not a declared field');
      }
      if (fieldKinds[nlField] != 'string') {
        return toolError(
          'nl_field "$nlField" must be a "string" field — a description '
          'is one sentence, not a tag list',
        );
      }
      if (constants.containsKey(nlField)) {
        return toolError(
          'nl_field "$nlField" cannot also be a constant: it takes a '
          'different value per image',
        );
      }
    }

    final rawAssign = args['assign'] ?? const <String, dynamic>{};
    if (rawAssign is! Map) {
      return toolError(
        '"assign" must be an object mapping tags to field names',
      );
    }
    final assign = <String, String>{};
    for (final entry in rawAssign.entries) {
      final tag = entry.key;
      final field = entry.value;
      if (tag is! String || field is! String) {
        return toolError('"assign" must map tag strings to field-name strings');
      }
      if (!fieldKinds.containsKey(field)) {
        return toolError(
          'assign: "$tag" → "$field", which is not a declared field',
        );
      }
      if (field == nlField) {
        return toolError(
          'assign: "$tag" cannot go to nl_field "$field", which is '
          'reserved for the description',
        );
      }
      if (constants.containsKey(field)) {
        return toolError(
          'assign: "$tag" → "$field", which already has a constant value',
        );
      }
      final folded = tagLookupKey(tag);
      final previous = assign[folded];
      if (previous != null && previous != field) {
        return toolError(
          'assign: "$tag" is assigned to both "$previous" and "$field"',
        );
      }
      assign[folded] = field;
    }

    final files = filterDatasetFiles(
      d,
      include: optStringList(args, 'include_tags'),
      exclude: optStringList(args, 'exclude_tags'),
      untaggedOnly: false,
      nameQuery: optString(args, 'name_query')?.toLowerCase(),
    );
    final overwrite = optBool(args, 'overwrite');

    const encoder = JsonEncoder.withIndent('  ');
    var written = 0;
    var unchanged = 0;
    var skippedExisting = 0;
    var skippedUncaptioned = 0;
    // Reported either way: carrying descriptions across is the point of
    // nl_field, and dropping them silently is the failure mode it exists
    // to make visible.
    var carriedDescriptions = 0;
    var droppedDescriptions = 0;
    final failures = <({String path, String error})>[];
    final unassignedSeen = <String>{};
    final edits = <CaptionEdit>[];

    for (final f in files) {
      if (OperationContext.stopped) break;
      final rel = p.relative(f.path, from: root);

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
      // An Anima Tag caption's trailing sentence is not a tag: it never
      // enters the buckets, and it only reaches the document through
      // nl_field.
      final split = source.format == CaptionFormat.animaTag
          ? splitAnimaParts(parts)
          : (tags: parts, nl: null);
      final tags = split.tags;
      final sourceNl = split.nl;
      if (tags.isEmpty && sourceNl == null) {
        skippedUncaptioned++;
        continue;
      }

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

      final buckets = <String, List<String>>{};
      for (final tag in tags) {
        final field = assign[tagLookupKey(tag)];
        if (field == null) unassignedSeen.add(tag);
        (buckets[field ?? unassignedField] ??= []).add(unescapeTagParens(tag));
      }
      String? collision;
      for (final bucket in buckets.entries) {
        if (fieldKinds[bucket.key] == 'string' && bucket.value.length > 1) {
          collision =
              'string field "${bucket.key}" got ${bucket.value.length} '
              'tags: ${bucket.value.join(", ")}';
          break;
        }
      }
      if (collision != null) {
        failures.add((path: rel, error: collision));
        continue;
      }

      final out = <String, dynamic>{};
      for (final field in fieldKinds.entries) {
        if (field.key == nlField) {
          out[field.key] = sourceNl ?? '';
          continue;
        }
        if (constants.containsKey(field.key)) {
          out[field.key] = constants[field.key];
          continue;
        }
        final bucket = buckets[field.key] ?? const <String>[];
        out[field.key] = field.value == 'string'
            ? (bucket.isEmpty ? '' : bucket.first)
            : bucket;
      }
      final text = encoder.convert(out);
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
      if (sourceNl != null) {
        nlField == null ? droppedDescriptions++ : carriedDescriptions++;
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
    const unassignedSample = 100;
    final unassignedList = unassignedSeen.toList();
    return toolOk({
      'scope': scopeLabel(d),
      'source_extension': source.extension,
      'target_extension': target.extension,
      'written': written,
      'unchanged': unchanged,
      'skipped_existing': skippedExisting,
      'skipped_uncaptioned': skippedUncaptioned,
      if (nlField != null) 'descriptions_carried': carriedDescriptions,
      if (droppedDescriptions > 0) 'descriptions_dropped': droppedDescriptions,
      if (failures.isNotEmpty) ...{
        'failed_images': failures.length,
        'failures': [
          for (final f in failures.take(sample))
            {'path': f.path, 'error': f.error},
        ],
        'failures_truncated': failures.length > sample,
      },
      if (ignoredConstants.isNotEmpty) 'ignored_constants': ignoredConstants,
      'unassigned_tags_seen': unassignedList.take(unassignedSample).toList(),
      if (unassignedList.length > unassignedSample)
        'unassigned_tags_truncated': true,
    });
  }),
);
