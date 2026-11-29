import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/merge_rules.dart';
import '../models/tag_group.dart';
import '../theme/app_theme.dart';

class SettingsService {
  // --- 新增：Common Tags ---
  Future<void> saveCommonTags(List<String> tags) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('commonTags', tags);
  }

  Future<List<String>> loadCommonTags() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('commonTags') ?? []; // 默认空列表
  }

  // --- Tag groups (JSON blob, see models/tag_group.dart) ---
  Future<void> saveTagGroups(List<TagGroup> groups) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tagGroups', encodeTagGroups(groups));
  }

  Future<List<TagGroup>> loadTagGroups() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString('tagGroups');
    return json == null ? const [] : decodeTagGroups(json);
  }

  /// Ids of the library sections the user has folded shut. The virtual
  /// "ungrouped" section stores under [collapsedUngroupedId].
  Future<void> saveCollapsedTagGroups(List<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('collapsedTagGroups', ids);
  }

  Future<List<String>> loadCollapsedTagGroups() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('collapsedTagGroups') ?? const [];
  }

  // --- 其他设置 (保持不变) ---
  Future<void> resetSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  /// Legacy single-extension setting. Still written (mirroring the default
  /// caption type) so downgrading to an older build keeps its extension.
  Future<void> saveCaptionExtension(String extension) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('captionExtension', extension);
  }

  Future<String> loadCaptionExtension() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('captionExtension') ?? '.txt';
  }

  // --- Caption 类型（JSON blob, 见 models/caption_type.dart）---

  Future<void> saveCaptionTypesJson(String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('captionTypes', json);
  }

  Future<String?> loadCaptionTypesJson() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('captionTypes');
  }

  /// 当前激活的 caption 类型 id；null 表示默认类型。
  Future<void> saveActiveCaptionTypeId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove('activeCaptionTypeId');
    } else {
      await prefs.setString('activeCaptionTypeId', id);
    }
  }

  Future<String?> loadActiveCaptionTypeId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('activeCaptionTypeId');
  }

  Future<void> saveCrossAxisCount(int count) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('crossAxisCount', count);
  }

  Future<int> loadCrossAxisCount() async {
    final prefs = await SharedPreferences.getInstance();
    // 1 = the row list, the navigator's default presentation.
    return prefs.getInt('crossAxisCount') ?? 1;
  }

  Future<void> saveThumbnailFill(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('thumbnailFill', value);
  }

  Future<bool> loadThumbnailFill() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('thumbnailFill') ?? true;
  }

  Future<void> saveIncludeSubdirectories(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('includeSubdirectories', value);
  }

  Future<bool> loadIncludeSubdirectories() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('includeSubdirectories') ?? false;
  }

  Future<void> saveBrowsingDirectory(String? path) async {
    final prefs = await SharedPreferences.getInstance();
    if (path == null) {
      await prefs.remove('browsingDirectory');
    } else {
      await prefs.setString('browsingDirectory', path);
    }
  }

  Future<String?> loadBrowsingDirectory() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('browsingDirectory');
  }

  /// 主题强调色，存 AppAccentChoice 的稳定字符串 id（teal/blue/…）。
  Future<void> saveAccentChoice(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('accentChoice', id);
  }

  Future<String?> loadAccentChoice() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('accentChoice');
  }

  Future<void> saveThemeMode(ThemeMode themeMode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', themeMode.name);
  }

  Future<ThemeMode> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final themeModeName = prefs.getString('themeMode');
    return ThemeMode.values.firstWhere(
      (e) => e.name == themeModeName,
      orElse: () => ThemeMode.system,
    );
  }

  static const double defaultLeftPanelWidth = AppMetrics.navigator;
  static const double defaultRightPanelWidth = AppMetrics.inspector;

  Future<void> savePanelWidths(double left, double right) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('leftPanelWidth', left);
    await prefs.setDouble('rightPanelWidth', right);
  }

  Future<(double, double)> loadPanelWidths() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      prefs.getDouble('leftPanelWidth') ?? defaultLeftPanelWidth,
      prefs.getDouble('rightPanelWidth') ?? defaultRightPanelWidth,
    );
  }

  /// 中栏预览区占中栏总高的比例（0-1）。设计稿的编辑器高 252 / 画布区
  /// 约 800，取其比例；已有用户的拖动结果照旧沿用。
  static const double defaultCenterSplit = 0.685;

  Future<void> saveCenterSplit(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('centerSplit', value);
  }

  Future<double> loadCenterSplit() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble('centerSplit') ?? defaultCenterSplit;
  }

  Future<void> saveAutoSave(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('autoSave', value);
  }

  Future<bool> loadAutoSave() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('autoSave') ?? true;
  }

  /// 界面字体，存 AppFontChoice 的稳定字符串 id（system/harmony/misans）。
  Future<void> saveFontChoice(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('fontChoice', id);
  }

  Future<String?> loadFontChoice() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('fontChoice');
  }

  Future<void> saveLocale(Locale locale) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('languageCode', locale.languageCode);
  }

  Future<Locale> loadLocale() async {
    final prefs = await SharedPreferences.getInstance();
    final languageCode = prefs.getString('languageCode');
    return Locale(languageCode ?? 'en');
  }

  /// How much of a tag's translation the chips show; stores TagGlossDisplay's
  /// stable string id (off/inline/tooltip).
  Future<void> saveTagGlossDisplay(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tagGlossDisplay', id);
  }

  Future<String?> loadTagGlossDisplay() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('tagGlossDisplay');
  }

  // --- AI 打标服务 (AiApiServer) ---
  static const String defaultAiServerUrl = 'http://127.0.0.1:50051';

  Future<void> saveAiServerUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('aiServerUrl', url);
  }

  Future<String> loadAiServerUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('aiServerUrl') ?? defaultAiServerUrl;
  }

  /// 上次选择的打标模型（完整 HuggingFace 仓库名），未选择时为 null。
  Future<void> saveAiModelName(String? modelName) async {
    final prefs = await SharedPreferences.getInstance();
    if (modelName == null) {
      await prefs.remove('aiModelName');
    } else {
      await prefs.setString('aiModelName', modelName);
    }
  }

  Future<String?> loadAiModelName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('aiModelName');
  }

  /// 用户覆盖的阈值；返回 null 表示用模型默认值。
  Future<void> saveAiThreshold(double? threshold) async {
    final prefs = await SharedPreferences.getInstance();
    if (threshold == null) {
      await prefs.remove('aiThreshold');
    } else {
      await prefs.setDouble('aiThreshold', threshold);
    }
  }

  Future<double?> loadAiThreshold() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble('aiThreshold');
  }

  /// 是否把 tag 里的下划线转为空格（默认 true）。
  Future<void> saveAiUnderscoreToSpaces(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('aiUnderscoreToSpaces', value);
  }

  Future<bool> loadAiUnderscoreToSpaces() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('aiUnderscoreToSpaces') ?? true;
  }

  /// 是否转义括号 ( ) -> \( \)（默认 false）。
  Future<void> saveAiEscapeParentheses(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('aiEscapeParentheses', value);
  }

  Future<bool> loadAiEscapeParentheses() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('aiEscapeParentheses') ?? false;
  }

  /// 对比视图的"仅新建议"筛选（默认 false）。
  Future<void> saveAiShowNewOnly(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('aiShowNewOnly', value);
  }

  Future<bool> loadAiShowNewOnly() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('aiShowNewOnly') ?? false;
  }

  /// 全局忽略标签：这些标签永远不出现在 AI 识别结果里。
  Future<void> saveAiIgnoreTags(List<String> tags) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('aiIgnoreTags', tags);
  }

  Future<List<String>> loadAiIgnoreTags() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('aiIgnoreTags') ?? [];
  }

  // --- LLM 助手 (agent) ---

  /// 已配置的 LLM 后端列表（JSON blob, 见 models/llm_models.dart）。
  Future<void> saveLlmProfilesJson(String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('llmProviderProfiles', json);
  }

  Future<String?> loadLlmProfilesJson() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('llmProviderProfiles');
  }

  /// 当前启用的后端 profile id；null 表示未选择。
  Future<void> saveLlmActiveProfileId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove('llmActiveProfileId');
    } else {
      await prefs.setString('llmActiveProfileId', id);
    }
  }

  Future<String?> loadLlmActiveProfileId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('llmActiveProfileId');
  }

  /// agent 写操作是否需要用户确认（默认 true；Phase 2 使用）。
  Future<void> saveAgentConfirmWrites(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('agentConfirmWrites', value);
  }

  Future<bool> loadAgentConfirmWrites() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('agentConfirmWrites') ?? true;
  }

  /// 用户自定义的预置提示词（JSON blob, 见 models/prompt_preset.dart）。
  Future<void> saveAgentPromptPresetsJson(String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('agentPromptPresets', json);
  }

  Future<String?> loadAgentPromptPresetsJson() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('agentPromptPresets');
  }

  /// 角色标准样本的合并规则（JSON blob, 见 models/merge_rules.dart）。
  Future<void> saveAgentMergeRulesJson(String json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('agentMergeRules', json);
  }

  Future<String?> loadAgentMergeRulesJson() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('agentMergeRules');
  }

  /// 单个 agent 会话的累计 token 硬上限。
  Future<void> saveAgentSessionTokenCap(int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('agentSessionTokenCap', value);
  }

  Future<int> loadAgentSessionTokenCap() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('agentSessionTokenCap') ?? 1000000;
  }

  /// 助手可选工具组（见 models/agent_tool_pack.dart）。存的是「开着的」id
  /// 列表：缺键表示首次运行，用默认值；空列表表示用户真的全关了。
  Future<void> saveAgentToolPacks(List<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('agentToolPacks', ids);
  }

  Future<List<String>?> loadAgentToolPacks() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('agentToolPacks');
  }

  static const double defaultAgentPanelWidth = 340;

  /// Height of the floating assistant. Width alone is not enough once the
  /// panel stops being a full-height column.
  static const double defaultAgentPanelHeight = 460;

  /// Distance from the workbench's bottom-right corner, in logical pixels.
  static const double defaultAgentPanelInset = 16;

  Future<void> saveAgentPanelHeight(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('agentPanelHeight', value);
  }

  Future<double> loadAgentPanelHeight() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble('agentPanelHeight') ?? defaultAgentPanelHeight;
  }

  /// Where the user dragged the panel: offsets of its right and bottom edges
  /// from the workbench's. Stored rather than a top-left position so the
  /// panel keeps its corner when the window is resized.
  Future<void> saveAgentPanelOffset(double right, double bottom) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('agentPanelRight', right);
    await prefs.setDouble('agentPanelBottom', bottom);
  }

  Future<(double, double)> loadAgentPanelOffset() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      prefs.getDouble('agentPanelRight') ?? defaultAgentPanelInset,
      prefs.getDouble('agentPanelBottom') ?? defaultAgentPanelInset,
    );
  }

  /// Collapsed to its header bar.
  Future<void> saveAgentPanelMinimized(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('agentPanelMinimized', value);
  }

  Future<bool> loadAgentPanelMinimized() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('agentPanelMinimized') ?? false;
  }

  Future<void> saveAgentPanelWidth(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('agentPanelWidth', value);
  }

  Future<double> loadAgentPanelWidth() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble('agentPanelWidth') ?? defaultAgentPanelWidth;
  }

  Future<void> saveAgentPanelOpen(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('agentPanelOpen', value);
  }

  Future<bool> loadAgentPanelOpen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('agentPanelOpen') ?? false;
  }

  // --- 批量打标 (batch tagging) ---

  /// 批量打标模式，存 BatchTagMode 的 name（overwrite/append）；未设置时为
  /// null，由调用方决定默认值（避免 service 反向依赖 state 层的枚举）。
  Future<void> saveBatchTagMode(String modeName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('batchTagMode', modeName);
  }

  Future<String?> loadBatchTagMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('batchTagMode');
  }

  /// 覆盖模式下要保留的已有标签。
  Future<void> saveBatchTagPreservedTags(List<String> tags) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('batchTagPreservedTags', tags);
  }

  Future<List<String>> loadBatchTagPreservedTags() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('batchTagPreservedTags') ?? [];
  }

  /// 覆盖模式下保留前 N 个已有标签（kohya keep-tokens 风格），默认 0。
  Future<void> saveBatchTagKeepFirstN(int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('batchTagKeepFirstN', value);
  }

  Future<int> loadBatchTagKeepFirstN() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('batchTagKeepFirstN') ?? 0;
  }

  /// 追加模式下的黑名单：这些标签不会被追加。
  Future<void> saveBatchTagBlacklist(List<String> tags) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('batchTagBlacklist', tags);
  }

  Future<List<String>> loadBatchTagBlacklist() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('batchTagBlacklist') ?? [];
  }

  /// 标准样本模式下选中的规则集 id（规则本体存在 agentMergeRules）。
  Future<void> saveBatchTagRulesId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove('batchTagRulesId');
    } else {
      await prefs.setString('batchTagRulesId', id);
    }
  }

  Future<String?> loadBatchTagRulesId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('batchTagRulesId');
  }

  /// 标准样本模式下服装证据的次级阈值（低于打标器主阈值）。
  Future<void> saveBatchTagEvidenceThreshold(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('batchTagEvidenceThreshold', value);
  }

  Future<double> loadBatchTagEvidenceThreshold() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getDouble('batchTagEvidenceThreshold') ??
        kDefaultEvidenceThreshold;
  }
}
