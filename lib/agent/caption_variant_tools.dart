/// Agent tools for datasets that carry several caption flavors side by side
/// (e.g. `.txt` WD14 tags next to `.ntxt` natural-language prose).
///
/// The rest of the tool set only ever sees the *active* caption type — the
/// one the dataset was scanned with. These tools are the deliberate escape
/// hatch: they audit which images have which variant files, read a variant
/// raw, and write one, so the model can verify coverage and generate one
/// flavor from another. They are only registered when more than one type is
/// enabled.
///
/// Writes join the shared [TagOps] undo stack via [TagOps.pushOperation];
/// undoing restores the variant file's bytes without touching the active
/// caption state (see the guard in [TagOps]'s replay).
library;

import 'dart:convert';

import 'package:path/path.dart' as p;

import '../models/caption_type.dart';
import '../models/operation_context.dart';
import '../services/dataset_store.dart';
import '../state/dataset_state.dart';
import '../state/tag_ops.dart';
import '../utils/tag_text.dart';
import 'agent_tools.dart';
import 'caption_to_json_tool.dart';
import 'caption_to_tags_tool.dart';
import 'dataset_tool_helpers.dart';

export 'dataset_tool_helpers.dart'
    show captionVariantPath, findCaptionType, unknownCaptionType;

/// Per-file text cap for read_caption_file; prose captions are short, so
/// anything past this is almost certainly not a caption at all.
const int _maxCaptionRead = 4000;

List<AgentTool> buildCaptionVariantTools(
  DatasetToolsDeps deps,
  TagOps tagOps,
) => [
  AgentTool(
    spec: const AgentToolSpec(
      name: 'check_caption_variants',
      description:
          'Audit which caption types each image has. Without arguments: '
          'per-type counts of images with a non-empty caption file, over '
          'the active scope. Pass `missing_extension` to page through the '
          'images lacking that type\'s caption file (the work list for '
          'generating one type from another), or `paths` for a per-image '
          'breakdown.',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'paths': {
            'type': 'array',
            'items': {'type': 'string'},
            'description':
                'image paths as returned by list_images (max 50); '
                'returns which caption types each one has',
          },
          'missing_extension': {
            'type': 'string',
            'description':
                'a configured caption extension (e.g. ".ntxt"); lists '
                'images that have no caption file of this type',
          },
          'limit': {
            'type': 'integer',
            'description': 'max missing paths to return (default 100)',
          },
          'offset': {'type': 'integer'},
        },
      },
    ),
    handler: (args) async {
      final root = deps.rootDir();
      if (root == null) return toolError('no dataset directory is open');
      final types = deps.captionTypes();
      final d = deps.dataset;

      final paths = optStringList(args, 'paths', maxLength: 50);
      if (paths.isNotEmpty) {
        final canonical = canonicalIndex(d);
        final out = <Map<String, dynamic>>[];
        for (final rel in paths) {
          if (OperationContext.stopped) break;
          final resolved = resolveDatasetPath(root, rel);
          final key = resolved == null ? null : canonical[resolved];
          if (key == null) {
            out.add({'path': rel, 'error': notFoundMessage(d, rel)});
            continue;
          }
          out.add({
            'path': rel,
            'captions': {
              for (final t in types) t.extension: await _hasVariant(d, t, key),
            },
          });
        }
        return toolOk({'images': out});
      }

      CaptionType? missingType;
      final missingExt = optString(args, 'missing_extension');
      if (missingExt != null) {
        missingType = findCaptionType(types, missingExt);
        if (missingType == null) {
          return toolError(unknownCaptionType(missingExt, types));
        }
      }
      final limit = optInt(args, 'limit', fallback: 100, min: 1, max: 500);
      final offset = optInt(args, 'offset', fallback: 0, min: 0);

      final present = {for (final t in types) t.extension: 0};
      final missing = <String>[];
      for (final f in d.scopedFiles) {
        if (OperationContext.stopped) break;
        for (final t in types) {
          if (OperationContext.stopped) break;
          if (await _hasVariant(d, t, f.path)) {
            present[t.extension] = present[t.extension]! + 1;
          } else if (t.extension == missingType?.extension) {
            missing.add(p.relative(f.path, from: root));
          }
        }
      }
      final page = missing.skip(offset).take(limit).toList();
      return toolOk({
        'scope': scopeLabel(d),
        'total_images': d.totalCount,
        'types': [
          for (final t in types)
            {
              'name': t.label,
              'extension': t.extension,
              'active': t.extension == d.captionExtension,
              'images_with_caption': present[t.extension],
              'images_missing': d.totalCount - present[t.extension]!,
            },
        ],
        if (missingType != null) ...{
          'missing_extension': missingType.extension,
          'offset': offset,
          'returned': page.length,
          'truncated': offset + page.length < missing.length,
          'missing_images': page,
        },
      });
    },
  ),
  AgentTool(
    spec: const AgentToolSpec(
      name: 'read_caption_file',
      description:
          'Read the raw text of a specific caption type\'s files for up '
          'to 20 images — the source material when generating one caption '
          'type from another. Unlike read_captions this does not parse '
          'tags: natural-language captions come back as-is.',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'paths': {
            'type': 'array',
            'items': {'type': 'string'},
            'description': 'image paths as returned by list_images (max 20)',
          },
          'extension': {
            'type': 'string',
            'description': 'a configured caption extension (e.g. ".txt")',
          },
        },
        'required': ['paths', 'extension'],
      },
    ),
    handler: (args) async {
      final root = deps.rootDir();
      if (root == null) return toolError('no dataset directory is open');
      final types = deps.captionTypes();
      final type = findCaptionType(types, requireString(args, 'extension'));
      if (type == null) {
        return toolError(
          unknownCaptionType(requireString(args, 'extension'), types),
        );
      }
      final paths = requireStringList(args, 'paths', maxLength: 20);
      final d = deps.dataset;
      final canonical = canonicalIndex(d);
      final out = <Map<String, dynamic>>[];
      for (final rel in paths) {
        if (OperationContext.stopped) break;
        final resolved = resolveDatasetPath(root, rel);
        final key = resolved == null ? null : canonical[resolved];
        if (key == null) {
          out.add({'path': rel, 'error': notFoundMessage(d, rel)});
          continue;
        }
        try {
          final text = await d.store.readCaption(captionVariantPath(key, type));
          if (text == null) {
            out.add({'path': rel, 'exists': false, 'text': ''});
            continue;
          }
          out.add({
            'path': rel,
            'exists': true,
            'text': text.length > _maxCaptionRead
                ? text.substring(0, _maxCaptionRead)
                : text,
            if (text.length > _maxCaptionRead) 'truncated': true,
          });
        } catch (e) {
          out.add({'path': rel, 'error': 'cannot read: $e'});
        }
      }
      // Pinned for the same reason as read_captions: a conversion sweep
      // reads sources once and then writes for many turns.
      return toolOk({
        'extension': type.extension,
        'captions': out,
      }, pinned: true);
    },
  ),
  AgentTool(
    isWrite: true,
    writeGuard: const WriteGuard.captions(
      singleImageArg: 'path',
      extensionArgs: ['extension', 'expect_tags_from'],
    ),
    spec: const AgentToolSpec(
      name: 'write_caption_file',
      description:
          'Overwrite one image\'s caption file of a specific caption type '
          'with exactly the given text — how a caption generated from '
          'another type gets written. The text is stored verbatim (prose '
          'stays prose), except that writing a JSON-format type rejects '
          'text that does not parse as JSON. JSON string values carry '
          'plain parentheses — never a caption\'s backslash-escaped \\( '
          'style. When restructuring tags into '
          'another format must not lose or invent any, set '
          'expect_tags_from: the write is then rejected unless its tags '
          'exactly match the source caption\'s; to reshape a caption into '
          'itself, set expect_same_tags and it is checked against the '
          'file\'s own current content. Writing the *active* type '
          'behaves exactly like write_caption. To reshape many JSON '
          'captions use restructure_json_captions — never loop this tool '
          'over a dataset. Undoable.',
      parametersSchema: {
        'type': 'object',
        'properties': {
          'path': {
            'type': 'string',
            'description': 'image path as returned by list_images',
          },
          'extension': {
            'type': 'string',
            'description': 'a configured caption extension (e.g. ".ntxt")',
          },
          'text': {'type': 'string'},
          'expect_tags_from': {
            'type': 'string',
            'description':
                'a configured caption extension (e.g. ".txt"): reject the '
                'write unless the tags found in the new text — every JSON '
                'string value for a JSON-format target, the '
                'comma-separated tags otherwise — exactly match that '
                'source caption\'s tags. Set it whenever converting one '
                'type into another must not lose or invent tags.',
          },
          'expect_same_tags': {
            'type': 'boolean',
            'description':
                'reject the write unless the new text carries exactly the '
                'tags this caption file already has — the guard for '
                'reshaping a caption in place (reordering JSON fields, '
                'moving tags between them). Cannot be combined with '
                'expect_tags_from.',
          },
          'ignore_keys': {
            'type': 'array',
            'items': {'type': 'string'},
            'description':
                'for a JSON-format target with expect_tags_from or '
                'expect_same_tags: keys whose values are not tags (e.g. a '
                'natural-language field) and are excluded from the '
                'comparison',
          },
        },
        'required': ['path', 'extension', 'text'],
      },
    ),
    handler: guardBusy(tagOps, (args) async {
      final root = deps.rootDir();
      if (root == null) return toolError('no dataset directory is open');
      final types = deps.captionTypes();
      final type = findCaptionType(types, requireString(args, 'extension'));
      if (type == null) {
        return toolError(
          unknownCaptionType(requireString(args, 'extension'), types),
        );
      }
      final rel = requireString(args, 'path');
      final text = args['text'];
      if (text is! String) {
        return toolError('missing required string parameter "text"');
      }
      final d = deps.dataset;
      final key = resolveImageKey(d, root, rel);
      if (key == null) {
        return toolError('image ${notFoundMessage(d, rel)}');
      }

      // A JSON caption that does not parse would poison whatever consumes
      // it downstream, so it is rejected before anything touches the disk.
      // The type's configured format decides, not its extension.
      dynamic decoded;
      final isJson = type.format == CaptionFormat.json;
      if (isJson) {
        try {
          decoded = jsonDecode(text);
        } on FormatException catch (e) {
          return toolError(
            'nothing was written for $rel: the text is not valid JSON — '
            '${e.message}${e.offset == null ? '' : ' (offset ${e.offset})'}',
          );
        }
      }

      int? verifiedTags;
      final ignoreKeys = optStringList(args, 'ignore_keys').toSet();
      final expectFrom = optString(args, 'expect_tags_from');
      final expectSame = optBool(args, 'expect_same_tags');
      if (expectSame && expectFrom != null) {
        return toolError(
          'nothing was written: expect_same_tags and expect_tags_from '
          'compare against different sources — set only one',
        );
      }
      if (expectSame) {
        final guard = await _checkUnchangedTags(
          store: d.store,
          target: type,
          key: key,
          rel: rel,
          decoded: decoded,
          isJson: isJson,
          text: text,
          ignoreKeys: ignoreKeys,
        );
        if (guard.error != null) return guard.error!;
        verifiedTags = guard.verified;
      }
      if (expectFrom != null) {
        final guard = await _checkLossless(
          deps: deps,
          types: types,
          target: type,
          sourceExtension: expectFrom,
          key: key,
          rel: rel,
          text: text,
          decoded: decoded,
          isJson: isJson,
          ignoreKeys: ignoreKeys,
        );
        if (guard.error != null) return guard.error!;
        verifiedTags = guard.verified;
      }

      // The active type's file is what the dataset state, the editor and the
      // undo replay all track; route through the same path as write_caption
      // so none of them fall out of sync.
      if (type.extension == d.captionExtension) {
        final result = await tagOps.rewriteOne(
          key,
          text,
          label: 'AI: write ${p.basename(key)}',
        );
        if (result.failed) {
          return toolError('nothing was written for $rel: ${result.error}');
        }
        return toolOk({
          'extension': type.extension,
          'written': result.written,
          'unchanged': result.unchanged,
          'tags_verified': ?verifiedTags,
        });
      }

      final captionPath = captionVariantPath(key, type);
      final String before;
      try {
        before = await d.store.readCaption(captionPath) ?? '';
      } catch (e) {
        return toolError(
          'nothing was written for $rel: cannot read "$captionPath": $e',
        );
      }
      if (before == text) {
        return toolOk({
          'extension': type.extension,
          'written': false,
          'unchanged': true,
          'tags_verified': ?verifiedTags,
        });
      }
      // This branch writes the file itself instead of going through
      // TagOps.rewriteOne (that path is taken above for the active type),
      // so nothing holds TagOps.busy for the write — without runExclusive
      // the UI's undo/redo stays enabled and could pop the stack mid-write.
      final result = await tagOps.runExclusive(() async {
        try {
          await d.store.writeCaption(captionPath, text);
        } catch (e) {
          return toolError(
            'nothing was written for $rel: cannot write "$captionPath": $e',
          );
        }
        tagOps.pushOperation(
          TagOperation(
            label: 'AI: write ${p.basename(captionPath)}',
            edits: [
              CaptionEdit(
                imagePath: key,
                captionPath: captionPath,
                before: before,
                after: text,
              ),
            ],
          ),
        );
        return toolOk({
          'extension': type.extension,
          'written': true,
          'unchanged': false,
          'tags_verified': ?verifiedTags,
        });
      });
      return result ??
          toolError(
            'another caption operation is still running; nothing was '
            'written — wait and retry',
          );
    }),
  ),
  buildConvertCaptionsToJsonTool(deps, tagOps),
  buildConvertCaptionsToTagsTool(deps, tagOps),
];

/// The outcome of a lossless guard (expect_tags_from / expect_same_tags):
/// an error to return verbatim, or the number of source tags the new text
/// was verified against.
typedef _LosslessCheck = ({AgentToolResult? error, int verified});

/// Verifies that the caption text about to be written carries exactly the
/// tags the file *already* holds — the guarantee behind reshaping a caption
/// into itself (reordering a JSON document's fields, moving tags between
/// them) rather than converting one type into another.
///
/// Both sides are read with the same grammar, which for JSON is the raw
/// multiset of string leaves: a restructure that quietly merged a tag
/// appearing under two fields into one did change the document, and must be
/// caught here rather than pass as "same tags". A missing or empty file has
/// no tags, so any non-empty write is rejected — creating a caption is not
/// reshaping one.
Future<_LosslessCheck> _checkUnchangedTags({
  required DatasetStore store,
  required CaptionType target,
  required String key,
  required String rel,
  required String text,
  required dynamic decoded,
  required bool isJson,
  required Set<String> ignoreKeys,
}) async {
  final path = captionVariantPath(key, target);
  String current;
  try {
    current = await store.readCaption(path) ?? '';
  } catch (e) {
    return (
      error: toolError(
        'nothing was written for $rel: cannot read "$path" to compare '
        'against: $e',
      ),
      verified: 0,
    );
  }

  List<String> currentTags;
  List<String> writtenTags;
  if (isJson) {
    dynamic before;
    try {
      before = current.trim().isEmpty ? null : jsonDecode(current);
    } on FormatException catch (e) {
      return (
        error: toolError(
          'nothing was written for $rel: its current ${target.extension} '
          'caption is not valid JSON (${e.message}), so there is no tag set '
          'to compare against — drop expect_same_tags to overwrite it',
        ),
        verified: 0,
      );
    }
    currentTags = jsonCaptionTags(before, ignoreKeys: ignoreKeys);
    writtenTags = jsonCaptionTags(decoded, ignoreKeys: ignoreKeys);
  } else {
    currentTags = parseCaptionText(current, format: target.format);
    writtenTags = parseCaptionText(text, format: target.format);
  }

  final match = matchPermutation(currentTags, writtenTags);
  if (match.unknown.isNotEmpty || match.missing.isNotEmpty) {
    return (
      error: toolError(
        'nothing was written: expect_same_tags was set but the new '
        '${target.extension} caption of $rel does not carry the same tags '
        'as the one on disk'
        '${match.missing.isEmpty ? '' : '; lost: ${match.missing.join(", ")}'}'
        '${match.unknown.isEmpty ? '' : '; invented or duplicated: '
                  '${match.unknown.join(", ")}'}'
        '. Its ${currentTags.length} current tags are: '
        '${currentTags.join(", ")}',
      ),
      verified: 0,
    );
  }
  return (error: null, verified: currentTags.length);
}

/// Verifies that the caption text about to be written carries exactly the
/// tags of the image's [sourceExtension] caption — the machine guarantee
/// behind "convert without losing or inventing tags".
///
/// Matching folds case and underscore style (via [matchPermutation]), so a
/// restyled spelling still counts as the same tag. Order is deliberately not
/// checked: a conversion regroups tags by design.
Future<_LosslessCheck> _checkLossless({
  required DatasetToolsDeps deps,
  required List<CaptionType> types,
  required CaptionType target,
  required String sourceExtension,
  required String key,
  required String rel,
  required String text,
  required dynamic decoded,
  required bool isJson,
  required Set<String> ignoreKeys,
}) async {
  final source = findCaptionType(types, sourceExtension);
  if (source == null) {
    return (
      error: toolError(unknownCaptionType(sourceExtension, types)),
      verified: 0,
    );
  }
  // Only the tag-list formats have a tag grammar to read the source with.
  if (!source.format.isTagList) {
    return (
      error: toolError(
        'expect_tags_from needs a tag-list caption type; '
        '"${source.extension}" is ${source.format.name}',
      ),
      verified: 0,
    );
  }
  if (!isJson && !target.format.isTagList) {
    return (
      error: toolError(
        'expect_tags_from cannot verify a ${target.format.name} target '
        '("${target.extension}"); it works for JSON-format and tag-list '
        'types',
      ),
      verified: 0,
    );
  }

  final d = deps.dataset;
  List<String> sourceTags;
  if (source.extension == d.captionExtension) {
    sourceTags = d.tagsOf(key);
  } else {
    try {
      final text = await d.store.readCaption(captionVariantPath(key, source));
      sourceTags = text == null
          ? const []
          : parseCaptionText(text, format: source.format);
    } catch (e) {
      return (
        error: toolError(
          'nothing was written for $rel: cannot read its '
          '${source.extension} caption: $e',
        ),
        verified: 0,
      );
    }
  }
  // Same reasoning as for the target below: an Anima Tag source's tail is a
  // sentence, not a tag the conversion has to carry across.
  if (source.format == CaptionFormat.animaTag) {
    sourceTags = splitAnimaParts(sourceTags).tags;
  }

  // An Anima Tag target's natural-language tail is new writing, not a tag the
  // source had to carry, so it is excluded from the comparison — the guard is
  // about tags surviving the conversion, and requiring the tail to match a
  // source tag would make the format impossible to write.
  final writtenTags = isJson
      ? jsonCaptionTags(decoded, ignoreKeys: ignoreKeys)
      : target.format == CaptionFormat.animaTag
      ? splitAnimaParts(parseAnimaTagText(text)).tags
      : parseTagText(text);
  final match = matchPermutation(sourceTags, writtenTags);
  if (match.unknown.isNotEmpty || match.missing.isNotEmpty) {
    return (
      error: toolError(
        'nothing was written: the new ${target.extension} caption does not '
        'carry the same tags as $rel\'s ${source.extension} caption'
        '${match.missing.isEmpty ? '' : '; lost: ${match.missing.join(", ")}'}'
        '${match.unknown.isEmpty ? '' : '; invented or duplicated: '
                  '${match.unknown.join(", ")}'}'
        '. The source\'s ${sourceTags.length} tags are: '
        '${sourceTags.join(", ")}',
      ),
      verified: 0,
    );
  }
  return (error: null, verified: sourceTags.length);
}

/// Whether the image has a non-empty caption file of this type. The active
/// type answers from the dataset state (the scan's authority); other types
/// are checked on disk, with a non-empty file as the proxy for "captioned".
Future<bool> _hasVariant(
  DatasetState dataset,
  CaptionType type,
  String imagePath,
) async {
  if (type.extension == dataset.captionExtension) {
    return dataset.hasCaption(imagePath);
  }
  try {
    return await dataset.store.isNonEmptyFile(
      captionVariantPath(imagePath, type),
    );
  } catch (_) {
    return false;
  }
}
