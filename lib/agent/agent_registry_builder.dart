/// Assembles the agent's [ToolRegistry] and system prompt from live app state.
///
/// Kept in `agent/` so `AgentChatState` only coordinates session lifecycle,
/// transcript state, and user approval prompts without importing every tool
/// module directly.
library;

import '../models/agent_tool_pack.dart';
import '../models/caption_type.dart';
import '../models/llm_models.dart';
import '../models/merge_rules.dart';
import '../state/ai_tagger_state.dart';
import '../state/app_state.dart';
import '../state/dataset_state.dart';
import '../state/image_operation_state.dart';
import '../state/tag_ops.dart';
import 'agent_session.dart';
import 'agent_tools.dart';
import 'caption_edit_tools.dart';
import 'caption_variant_tools.dart';
import 'dataset_tools.dart';
import 'image_preprocess_tools.dart';
import 'json_caption_tools.dart';
import 'media_tools.dart';
import 'merge_rule_tools.dart';
import 'tag_library_tools.dart';
import 'tag_translation_tools.dart';

/// Builds the [ToolRegistry] for a session using [profile].
ToolRegistry buildAgentToolRegistry({
  required AppState app,
  required DatasetState dataset,
  required TagOps tagOps,
  required AiTaggerState aiTagger,
  ImageOperationState? imageOperations,
  String? Function()? approvedImageUndoDigest,
  required LlmProviderProfile profile,
  required Future<CharacterMergeRules> Function(CharacterMergeRules)
  onSaveMergeRules,
  required AgentTool askUserTool,
}) {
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
        approvedUndoDigest: approvedImageUndoDigest,
        supportsVision: profile.supportsVision,
      ),
    ...buildWriteTools(deps, tagOps),
    // Unconditional despite living beside the variant tools: editing tags in
    // bulk is core, and it takes an extension only so a non-active type is
    // reachable too.
    ...buildCaptionEditTools(deps, tagOps),
    if (multiType || structuredTypes) ...buildCaptionVariantTools(deps, tagOps),
    if (jsonTypes) ...buildJsonCaptionTools(deps, tagOps),
    ...buildTaggerTools(deps, aiTagger),
    if (profile.supportsVision) ...buildVisionTools(deps),
    // Optional packs. Their schemas ride along on every single turn, so a
    // pack the user never asks for is a standing tax on the context window,
    // not a one-off — see AgentToolPack.
    if (app.isAgentToolPackEnabled(AgentToolPack.mergeRules))
      ...buildMergeRuleTools(onSaveMergeRules),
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
    askUserTool,
  ]);
}

/// Builds the system prompt for a session using [profile] and current state.
String buildAgentSessionSystemPrompt({
  required AppState app,
  required DatasetState dataset,
  required LlmProviderProfile profile,
  required bool imagePreprocessEnabled,
}) {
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
  return buildAgentSystemPrompt(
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
    imagePreprocessEnabled: imagePreprocessEnabled,
    libraryToolsEnabled: app.isAgentToolPackEnabled(AgentToolPack.tagLibrary),
    translationToolsEnabled: app.isAgentToolPackEnabled(
      AgentToolPack.tagTranslation,
    ),
  );
}
