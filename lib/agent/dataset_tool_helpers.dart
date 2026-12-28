/// Shared dependencies, guards, path resolvers, and caption-type helpers used
/// across the dataset, caption-edit, caption-variant, JSON, and media tools.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/caption_type.dart';
import '../models/tag_group.dart';
import '../state/dataset_state.dart';
import '../state/tag_ops.dart';
import '../utils/tag_text.dart';
import 'agent_tools.dart';

class DatasetToolsDeps {
  const DatasetToolsDeps({
    required this.dataset,
    required this.rootDir,
    required this.libraryTags,
    required this.tagGroups,
    this.captionTypes = _noCaptionTypes,
  });

  static List<CaptionType> _noCaptionTypes() => const [];

  final DatasetState dataset;

  /// The currently open dataset directory, or null when none is open.
  final String? Function() rootDir;

  final List<String> Function() libraryTags;
  final List<TagGroup> Function() tagGroups;

  /// The *enabled* caption types, default first. The active one is whichever
  /// matches [DatasetState.captionExtension] — the scan is the authority, not
  /// the settings, which can change mid-conversation.
  final List<CaptionType> Function() captionTypes;
}

/// Wraps a write handler so it refuses to run while [TagOps] is busy —
/// without this, [TagOps] would return "0 files changed", which the model
/// reads as "no image matched" and moves on from a write that never
/// happened. Shared with the caption-variant write tools.
AgentToolHandler guardBusy(TagOps tagOps, AgentToolHandler inner) =>
    (args) async {
      if (tagOps.busy) {
        return toolError(
          'another caption operation is still running; nothing was '
          'written — wait and retry',
        );
      }
      return inner(args);
    };

/// Like [guardBusy], but holds [TagOps.busy] for [inner]'s entire run
/// instead of only checking it on entry — for handlers that write captions
/// themselves (their own `DatasetStore.writeCaption` loop plus a
/// [TagOps.pushOperation] at the end) rather than going through [TagOps.rewriteOne]/[TagOps]'s
/// batch rewrites, which already lock internally. Without this, [TagOps.busy]
/// stays false for the whole sweep, so the UI's undo/redo (gated on
/// [TagOps.canUndo]/[TagOps.canRedo], which only check [TagOps.busy]) stays
/// enabled and can run concurrently with a mid-sweep batch write, corrupting
/// both the files and the undo stack. Do not use this to wrap a handler that
/// itself calls [TagOps.rewriteOne] or another [TagOps] batch method — those
/// would see the lock already held and silently no-op.
AgentToolHandler guardBusyExclusive(TagOps tagOps, AgentToolHandler inner) =>
    (args) async {
      final result = await tagOps.runExclusive(() => inner(args));
      if (result == null) {
        return toolError(
          'another caption operation is still running; nothing was '
          'written — wait and retry',
        );
      }
      return result;
    };

/// The "no such image" message. It has to name the scope when one is active:
/// a path that merely sits in another subdirectory reads as a typo otherwise,
/// and the model retries it instead of asking about the scope.
String notFoundMessage(DatasetState dataset, String rel) {
  final scope = dataset.activeSubdirectory;
  if (scope == null) return 'not found in dataset: $rel';
  return 'not found in the active scope (subdirectory '
      '"${scope.isEmpty ? '.' : scope}"): $rel';
}

/// How the active subdirectory scope is described to the model.
String scopeLabel(DatasetState dataset) {
  final scope = dataset.activeSubdirectory;
  if (scope == null) return 'whole dataset';
  return 'subdirectory "${scope.isEmpty ? '.' : scope}" only';
}

/// The images of the active scope that pass the shared list_images-style
/// filters — the file list every batch write sweeps.
List<File> filterDatasetFiles(
  DatasetState dataset, {
  required List<String> include,
  required List<String> exclude,
  required bool untaggedOnly,
  String? nameQuery,
}) {
  final out = <File>[];
  for (final f in dataset.scopedFiles) {
    if (nameQuery != null &&
        !p.basename(f.path).toLowerCase().contains(nameQuery)) {
      continue;
    }
    if (untaggedOnly && dataset.hasCaption(f.path)) continue;
    final tags = dataset.tagsOf(f.path).toSet();
    if (include.isNotEmpty && !include.every(tags.contains)) continue;
    if (exclude.isNotEmpty && exclude.any(tags.contains)) continue;
    out.add(f);
  }
  return out;
}

/// Canonicalized path → the dataset's own path key, over the active scope
/// only: an image the model may not write to must not resolve at all.
/// Canonicalizing tolerates the case and separator differences a model
/// introduces on Windows.
Map<String, String> canonicalIndex(DatasetState dataset) => {
  for (final f in dataset.scopedFiles) p.canonicalize(f.path): f.path,
};

/// Resolves one model-supplied relative path to the dataset's path key, or
/// null when it escapes the root or names no image in the dataset.
String? resolveImageKey(DatasetState dataset, String root, String rel) {
  final resolved = resolveDatasetPath(root, rel);
  return resolved == null ? null : canonicalIndex(dataset)[resolved];
}

/// Returns the [limit] most frequent tags in [counts], highest count first,
/// to keep a batch tool's audit summary small.
Map<String, int> topTagCounts(Map<String, int> counts, {int limit = 60}) {
  final entries = counts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return {for (final e in entries.take(limit)) e.key: e.value};
}

/// The outcome of lining a model-supplied tag order up against a caption's
/// own tags: [ordered] is the reordered caption, [unknown] the entries that
/// match no tag on the image, [missing] the tags left out of the order.
typedef PermutationMatch = ({
  List<String> ordered,
  List<String> unknown,
  List<String> missing,
});

/// Maps a requested tag order onto the caption's own tag spellings.
///
/// Matching folds case and underscore style ([tagLookupKey]), so a model
/// that types `long hair` where the file says `long_hair` still reorders
/// instead of silently rewording — [ordered] always carries the file's
/// original spelling. Anything that does not line up one-to-one is reported
/// rather than written, which is what keeps a reorder from inventing or
/// dropping tags.
PermutationMatch matchPermutation(List<String> current, List<String> order) {
  final remaining = <String, List<String>>{};
  for (final tag in current) {
    (remaining[tagLookupKey(tag)] ??= <String>[]).add(tag);
  }
  final ordered = <String>[];
  final unknown = <String>[];
  for (final tag in order) {
    final bucket = remaining[tagLookupKey(tag)];
    if (bucket == null || bucket.isEmpty) {
      unknown.add(tag);
      continue;
    }
    ordered.add(bucket.removeAt(0));
  }
  return (
    ordered: ordered,
    unknown: unknown,
    missing: [for (final bucket in remaining.values) ...bucket],
  );
}

/// Resolves a model-supplied path against the dataset root; returns the
/// canonicalized absolute path, or null when it escapes the root.
String? resolveDatasetPath(String root, String path) {
  final abs = p.isAbsolute(path) ? p.normalize(path) : p.join(root, path);
  final canonical = p.canonicalize(abs);
  final canonicalRoot = p.canonicalize(root);
  if (canonical != canonicalRoot && !p.isWithin(canonicalRoot, canonical)) {
    return null;
  }
  return canonical;
}

String captionVariantPath(String imagePath, CaptionType type) =>
    captionPathOf(imagePath, type.extension);

/// Resolves a model-supplied extension (with or without the dot, any case)
/// against the enabled types.
CaptionType? findCaptionType(List<CaptionType> types, String extension) {
  var normalized = extension.trim().toLowerCase();
  if (!normalized.startsWith('.')) normalized = '.$normalized';
  for (final t in types) {
    if (t.extension == normalized) return t;
  }
  return null;
}

String unknownCaptionType(String extension, List<CaptionType> types) =>
    '"$extension" is not a configured caption type; available: '
    '${types.map((t) => '${t.extension} (${t.label})').join(', ')}';
