import 'dart:io';

import 'package:dataset_training_tool/agent/agent_registry_builder.dart';
import 'package:dataset_training_tool/agent/agent_tools.dart';
import 'package:dataset_training_tool/models/agent_tool_pack.dart';
import 'package:dataset_training_tool/models/caption_type.dart';
import 'package:dataset_training_tool/models/llm_models.dart';
import 'package:dataset_training_tool/services/settings_service.dart';
import 'package:dataset_training_tool/state/ai_tagger_state.dart';
import 'package:dataset_training_tool/state/app_state.dart';
import 'package:dataset_training_tool/state/dataset_state.dart';
import 'package:dataset_training_tool/state/image_operation_state.dart';
import 'package:dataset_training_tool/state/tag_ops.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'all registered write tools declare expected WriteGuard metadata',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsService();
      final app = AppState(settings);
      await app.loadSettings();
      await app.updateCaptionTypes(const [
        CaptionType(id: CaptionType.defaultId, name: 'WD14', extension: '.txt'),
        CaptionType(
          id: 'nlp',
          name: 'NLP',
          extension: '.ntxt',
          format: CaptionFormat.prose,
        ),
        CaptionType(
          id: 'json',
          name: 'Anima JSON',
          extension: '.json',
          format: CaptionFormat.json,
        ),
      ]);
      for (final pack in AgentToolPack.values) {
        await app.updateAgentToolPack(pack, true);
      }

      final dataset = DatasetState();
      final tagOps = TagOps(dataset: dataset);
      final aiTagger = AiTaggerState(settings);
      final imageOperations = ImageOperationState(
        dataset: dataset,
        tagOps: tagOps,
        serverUrl: () => '',
      );
      addTearDown(imageOperations.dispose);
      addTearDown(aiTagger.dispose);
      addTearDown(tagOps.dispose);
      addTearDown(dataset.dispose);

      const profile = LlmProviderProfile(
        id: 'test',
        name: 'Test',
        kind: LlmApiKind.openaiCompat,
        baseUrl: 'https://example.invalid',
        apiKey: '',
        model: 'test-model',
        supportsVision: true,
      );

      final registry = buildAgentToolRegistry(
        app: app,
        dataset: dataset,
        tagOps: tagOps,
        aiTagger: aiTagger,
        imageOperations: imageOperations,
        profile: profile,
        onSaveMergeRules: (rules) async => rules,
        askUserTool: AgentTool(
          spec: const AgentToolSpec(
            name: 'ask_user',
            description: 'ask',
            parametersSchema: {'type': 'object', 'properties': {}},
          ),
          handler: (_) async => toolOk({}),
        ),
      );

      final writeTools = {
        for (final spec in registry.specs)
          if (registry.find(spec.name)!.isWrite)
            spec.name: registry.find(spec.name)!.writeGuard,
      };

      expect(
        writeTools.keys.toSet(),
        equals({
          'apply_image_operation_plan',
          'undo_image_operation',
          'sort_captions_everywhere',
          'reorder_caption',
          'write_caption',
          'undo_last_operation',
          'edit_captions',
          'write_caption_file',
          'convert_captions_to_json',
          'convert_captions_to_tags',
          'restructure_json_captions',
          'edit_json_captions',
          'remove_library_tags',
          'manage_tag_groups',
        }),
      );

      // Non-caption write tools skip caption snapshots.
      for (final name in [
        'remove_library_tags',
        'manage_tag_groups',
        'apply_image_operation_plan',
        'undo_image_operation',
      ]) {
        expect(writeTools[name]!.checksCaptions, isFalse, reason: name);
        expect(writeTools[name]!.singleImageArg, isNull, reason: name);
        expect(writeTools[name]!.extensionArgs, isEmpty, reason: name);
        expect(writeTools[name]!.allTypes, isFalse, reason: name);
      }

      // Single-image caption write tools declare their path arg.
      for (final name in ['write_caption', 'reorder_caption']) {
        expect(writeTools[name]!.checksCaptions, isTrue, reason: name);
        expect(writeTools[name]!.singleImageArg, 'path', reason: name);
        expect(writeTools[name]!.extensionArgs, isEmpty, reason: name);
        expect(writeTools[name]!.allTypes, isFalse, reason: name);
      }

      expect(writeTools['write_caption_file']!.checksCaptions, isTrue);
      expect(writeTools['write_caption_file']!.singleImageArg, 'path');
      expect(writeTools['write_caption_file']!.extensionArgs, [
        'extension',
        'expect_tags_from',
      ]);
      expect(writeTools['write_caption_file']!.allTypes, isFalse);

      // Undo spans all configured caption types.
      expect(writeTools['undo_last_operation']!.checksCaptions, isTrue);
      expect(writeTools['undo_last_operation']!.allTypes, isTrue);
      expect(writeTools['undo_last_operation']!.singleImageArg, isNull);
      expect(writeTools['undo_last_operation']!.extensionArgs, isEmpty);

      // Batch caption tools declare their extension args.
      for (final name in [
        'edit_captions',
        'edit_json_captions',
        'restructure_json_captions',
      ]) {
        expect(writeTools[name]!.checksCaptions, isTrue, reason: name);
        expect(writeTools[name]!.singleImageArg, isNull, reason: name);
        expect(writeTools[name]!.extensionArgs, ['extension'], reason: name);
        expect(writeTools[name]!.allTypes, isFalse, reason: name);
      }

      for (final name in [
        'convert_captions_to_json',
        'convert_captions_to_tags',
      ]) {
        expect(writeTools[name]!.checksCaptions, isTrue, reason: name);
        expect(writeTools[name]!.singleImageArg, isNull, reason: name);
        expect(writeTools[name]!.extensionArgs, [
          'source_extension',
          'target_extension',
        ], reason: name);
        expect(writeTools[name]!.allTypes, isFalse, reason: name);
      }

      // sort_captions_everywhere operates on the active caption type.
      expect(writeTools['sort_captions_everywhere']!.checksCaptions, isTrue);
      expect(writeTools['sort_captions_everywhere']!.singleImageArg, isNull);
      expect(writeTools['sort_captions_everywhere']!.extensionArgs, isEmpty);
      expect(writeTools['sort_captions_everywhere']!.allTypes, isFalse);
    },
  );

  test(
    'buildAgentSessionSystemPrompt includes scope and non-default caption types',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsService();
      final app = AppState(settings);
      await app.loadSettings();
      await app.updateCaptionTypes(const [
        CaptionType(id: CaptionType.defaultId, name: 'WD14', extension: '.txt'),
        CaptionType(
          id: 'nlp',
          name: 'NLP',
          extension: '.ntxt',
          format: CaptionFormat.prose,
        ),
        CaptionType(
          id: 'json',
          name: 'Anima JSON',
          extension: '.json',
          format: CaptionFormat.json,
        ),
      ]);
      final temp = await Directory.systemTemp.createTemp('prompt_scope_');
      addTearDown(() => temp.delete(recursive: true));
      await Directory(p.join(temp.path, 'sub_a')).create();
      await File(p.join(temp.path, 'sub_a', '1.png')).writeAsBytes([1]);
      await File(p.join(temp.path, 'sub_a', '1.txt')).writeAsString('tag_a');
      await app.setBrowsingDirectory(temp.path);

      final dataset = DatasetState();
      addTearDown(dataset.dispose);
      await dataset.scan(
        directoryPath: temp.path,
        recursive: true,
        captionExtension: '.txt',
      );
      dataset.setSubdirectory('sub_a');

      const profile = LlmProviderProfile(
        id: 'test',
        name: 'Test',
        kind: LlmApiKind.openaiCompat,
        baseUrl: 'https://example.invalid',
        apiKey: '',
        model: 'test-model',
        supportsVision: false,
      );

      final prompt = buildAgentSessionSystemPrompt(
        app: app,
        dataset: dataset,
        profile: profile,
        imagePreprocessEnabled: false,
      );

      expect(prompt, contains('scope: subdirectory "sub_a" only'));
      expect(prompt, contains('NLP (.ntxt, natural-language prose)'));
      expect(prompt, contains('Anima JSON (.json, json format)'));
    },
  );
}
