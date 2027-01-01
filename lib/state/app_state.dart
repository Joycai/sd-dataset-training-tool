import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../models/agent_tool_pack.dart';
import '../models/caption_type.dart';
import '../models/llm_models.dart';
import '../models/merge_rules.dart';
import '../models/prompt_preset.dart';
import '../models/tag_group.dart';
import '../models/tag_translation.dart';
import '../services/danbooru_meta_service.dart';
import '../services/font_service.dart';
import '../services/settings_service.dart';
import '../services/tag_dictionary_service.dart';
import '../services/tag_translation_service.dart';
import '../theme/app_theme.dart';

class AppState extends ChangeNotifier {
  final SettingsService _settingsService;

  /// The settings store this state was built with. Views take it from here
  /// instead of constructing their own, so `main.dart` stays the only place
  /// that creates one.
  SettingsService get settingsService => _settingsService;

  /// 字体下载/注册状态。下载进度只由进度对话框直接监听 FontService；
  /// AppState 仅在解析出的字体家族真正变化时才转发通知，否则下载期间
  /// 每个进度包都会重建 MaterialApp 整树。
  final FontService fontService = FontService();
  String? _lastFontFamily;

  /// Danbooru tag dictionary behind caption autocomplete. Held here rather
  /// than in the workbench's provider tree because the settings dialog — a
  /// route above it — also has to reach it.
  ///
  /// Deliberately *not* forwarded through [notifyListeners]: it notifies on
  /// every 256 KB of a download, and the only widgets that care listen to it
  /// directly.
  final TagDictionaryService tagDictionary;

  /// UI-only translations for the tags in [tagDictionary], one glossary per
  /// app language. Held here for the same reason the dictionary is — the
  /// settings dialog and the dictionary manager both live above the workbench.
  ///
  /// Also deliberately not forwarded through [notifyListeners]: a bulk
  /// translation run notifies per batch, and the widgets that render glosses
  /// subscribe through [TagGlossScope] instead.
  final TagTranslationService tagTranslations;

  /// What danbooru answered about each tag ever looked up — other names, wiki
  /// excerpt, or "danbooru has no such tag". Held here for the same reason the
  /// other two are, and likewise not forwarded through [notifyListeners]: the
  /// dictionary manager subscribes directly.
  final DanbooruMetaService danbooruMeta;

  /// The tag services are injectable so tests can point them at a temp
  /// directory instead of the real application support folder.
  AppState(
    this._settingsService, {
    TagDictionaryService? tagDictionary,
    TagTranslationService? tagTranslations,
    DanbooruMetaService? danbooruMeta,
  }) : tagDictionary = tagDictionary ?? TagDictionaryService(),
       tagTranslations = tagTranslations ?? TagTranslationService(),
       danbooruMeta = danbooruMeta ?? DanbooruMetaService() {
    fontService.addListener(_onFontServiceChanged);
  }

  void _onFontServiceChanged() {
    final family = fontService.familyFor(_fontChoice);
    if (family == _lastFontFamily) return;
    _lastFontFamily = family;
    notifyListeners();
  }

  @override
  void dispose() {
    fontService.removeListener(_onFontServiceChanged);
    fontService.dispose();
    tagDictionary.dispose();
    tagTranslations.dispose();
    danbooruMeta.dispose();
    super.dispose();
  }

  // --- Common Tags State ---
  late List<String> _commonTags;
  List<String> get commonTags => _commonTags;

  Future<void> updateCommonTags(List<String> tags) async {
    _commonTags = tags;
    _ungroupedTagsCache = null;
    notifyListeners();
    await _settingsService.saveCommonTags(tags);
    await _pruneGroups();
  }

  Future<void> addCommonTags(List<String> tags) async {
    // De-duplicate against existing tags and within the input itself.
    final seen = _commonTags.toSet();
    final newTags = tags.where(seen.add).toList();
    if (newTags.isNotEmpty) {
      _commonTags.addAll(newTags);
      _ungroupedTagsCache = null;
      notifyListeners();
      await _settingsService.saveCommonTags(_commonTags);
    }
  }

  Future<void> removeCommonTags(List<String> tags) async {
    final doomed = tags.toSet();
    _commonTags.removeWhere(doomed.contains);
    _ungroupedTagsCache = null;
    notifyListeners();
    await _settingsService.saveCommonTags(_commonTags);
    await _pruneGroups();
  }

  /// Collapses [sources] into the single tag [target].
  ///
  /// Library-side only — the captions on disk are a separate, undoable
  /// rewrite ([TagOps.mergeEverywhere]), because merging two near-duplicate
  /// entries in the library is a reasonable thing to do *without* touching a
  /// dataset that may not even be open.
  ///
  /// [target] lands where the first source sat, so a merge does not reshuffle
  /// the library, and inherits that source's group. Sources that are not in
  /// the library are ignored; a [target] that is already in the library keeps
  /// its own position instead.
  Future<void> mergeCommonTags(List<String> sources, String target) async {
    final name = target.trim();
    if (name.isEmpty) return;
    final doomed = sources.where((t) => t != name).toSet();
    final firstIndex = _commonTags.indexWhere(doomed.contains);
    if (firstIndex < 0) return;
    // The group the merged tag joins: the first source's, so a merge inside
    // one group stays in it. Read before the removal empties the group.
    final group = _tagToGroup[_commonTags[firstIndex]];
    final hadTarget = _commonTags.contains(name);
    _commonTags = [
      for (var i = 0; i < _commonTags.length; i++)
        if (i == firstIndex && !hadTarget)
          name
        else if (!doomed.contains(_commonTags[i]))
          _commonTags[i],
    ];
    _ungroupedTagsCache = null;
    notifyListeners();
    await _settingsService.saveCommonTags(_commonTags);
    // Prune first: it drops the doomed tags from their groups. Then place the
    // survivor, unless the target already had a group of its own.
    await _pruneGroups();
    if (!hadTarget && group != null) await moveTagsToGroup([name], group.id);
  }

  // --- Collapsed library sections ---
  //
  // Which groups are folded shut is a browsing preference, not library data:
  // it survives restarts but never travels with an export.

  Set<String> _collapsedGroups = {};

  bool isTagGroupCollapsed(String id) => _collapsedGroups.contains(id);

  /// Number of sections currently folded, for the "expand/collapse all" toggle.
  int get collapsedTagGroupCount => _collapsedGroups.length;

  Future<void> setTagGroupCollapsed(String id, bool collapsed) async {
    if (collapsed ? !_collapsedGroups.add(id) : !_collapsedGroups.remove(id)) {
      return;
    }
    notifyListeners();
    await _settingsService.saveCollapsedTagGroups(_collapsedGroups.toList());
  }

  /// Folds or unfolds every section at once ([ids] must include the virtual
  /// [kUngroupedSectionId] when it is on screen).
  Future<void> setAllTagGroupsCollapsed(
    Iterable<String> ids, {
    required bool collapsed,
  }) async {
    final next = collapsed ? {..._collapsedGroups, ...ids} : <String>{};
    if (next.length == _collapsedGroups.length &&
        next.containsAll(_collapsedGroups)) {
      return;
    }
    _collapsedGroups = next;
    notifyListeners();
    await _settingsService.saveCollapsedTagGroups(_collapsedGroups.toList());
  }

  // --- Tag groups ---
  //
  // Groups reference library tags by value; membership is exclusive (a tag is
  // in at most one group). Everything not referenced is implicitly
  // "ungrouped". Any change to the library prunes dangling references.

  late List<TagGroup> _tagGroups;
  Map<String, TagGroup> _tagToGroup = {};
  List<String>? _ungroupedTagsCache;

  List<TagGroup> get tagGroups => _tagGroups;

  /// The group [tag] belongs to, or null when ungrouped / not in the library.
  TagGroup? groupOfTag(String tag) => _tagToGroup[tag];

  /// Library tags not referenced by any group, in library order.
  List<String> get ungroupedTags => _ungroupedTagsCache ??= _commonTags
      .where((t) => !_tagToGroup.containsKey(t))
      .toList();

  void _rebuildTagToGroup() {
    _tagToGroup = {
      for (final group in _tagGroups)
        for (final tag in group.tags) tag: group,
    };
    _ungroupedTagsCache = null;
  }

  Future<void> _saveGroups() async {
    _rebuildTagToGroup();
    notifyListeners();
    await _settingsService.saveTagGroups(_tagGroups);
  }

  /// Drops group members that no longer exist in the library. Keeps empty
  /// groups — deleting a group is an explicit user action.
  Future<void> _pruneGroups() async {
    final library = _commonTags.toSet();
    var changed = false;
    _tagGroups = [
      for (final group in _tagGroups)
        () {
          final kept = group.tags.where(library.contains).toList();
          if (kept.length != group.tags.length) changed = true;
          return kept.length == group.tags.length
              ? group
              : group.copyWith(tags: kept);
        }(),
    ];
    if (changed) await _saveGroups();
  }

  // Timestamp alone can collide when groups are created back-to-back within
  // one clock tick; the counter makes ids unique within the process.
  static int _groupIdCounter = 0;

  Future<TagGroup> createTagGroup(String name, int color) async {
    final group = TagGroup(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_groupIdCounter++}',
      name: name,
      color: color,
      tags: const [],
    );
    _tagGroups = [..._tagGroups, group];
    await _saveGroups();
    return group;
  }

  Future<void> updateTagGroup(String id, {String? name, int? color}) async {
    _tagGroups = [
      for (final g in _tagGroups)
        g.id == id ? g.copyWith(name: name, color: color) : g,
    ];
    await _saveGroups();
  }

  /// Deletes the group; its tags fall back to ungrouped.
  Future<void> deleteTagGroup(String id) async {
    _tagGroups = _tagGroups.where((g) => g.id != id).toList();
    await _saveGroups();
  }

  /// Moves the group with [id] by [delta] steps in the section order
  /// (clamped at the ends). The ungrouped section is virtual and always
  /// renders last, so it never takes part.
  Future<void> reorderTagGroup(String id, int delta) async {
    final index = _tagGroups.indexWhere((g) => g.id == id);
    if (index < 0) return;
    final target = (index + delta).clamp(0, _tagGroups.length - 1);
    if (target == index) return;
    final next = [..._tagGroups];
    next.insert(target, next.removeAt(index));
    _tagGroups = next;
    await _saveGroups();
  }

  /// Reorders the groups so the ones named in [ids] come first, in that
  /// order. Ids that do not exist are ignored; groups left out keep their
  /// relative order behind the listed ones — a caller that only wants to lift
  /// one group to the top does not have to enumerate the whole library.
  Future<void> setTagGroupOrder(List<String> ids) async {
    final byId = {for (final g in _tagGroups) g.id: g};
    final seen = <String>{};
    final head = [
      for (final id in ids)
        if (byId.containsKey(id) && seen.add(id)) byId[id]!,
    ];
    if (head.isEmpty) return;
    final next = [
      ...head,
      for (final g in _tagGroups)
        if (!seen.contains(g.id)) g,
    ];
    _tagGroups = next;
    await _saveGroups();
  }

  /// Removes every tag from the library. Groups survive (emptied) so a
  /// re-import or fresh tagging session keeps the structure.
  Future<void> clearCommonTags() => updateCommonTags(<String>[]);

  /// Serializes the library for transfer. Group ids are local and omitted —
  /// import matches groups by name. [groupsOnly] exports just the group
  /// definitions (name + color) without any tags.
  String exportLibraryJson({bool groupsOnly = false}) {
    return const JsonEncoder.withIndent('  ').convert({
      'version': 1,
      'groups': [
        for (final g in _tagGroups)
          {'name': g.name, 'color': g.color, if (!groupsOnly) 'tags': g.tags},
      ],
      if (!groupsOnly) 'ungrouped': ungroupedTags,
    });
  }

  /// Imports a library export produced by [exportLibraryJson] (either
  /// flavor). Merge semantics:
  ///
  /// - groups are matched by name; missing ones are created with the file's
  ///   color, existing ones keep their local color;
  /// - tags listed under a group are added to the library when new and moved
  ///   into that group (the file is authoritative for tags it mentions);
  /// - "ungrouped" tags are added to the library when new but never pulled
  ///   out of a local group they already belong to.
  ///
  /// Throws [FormatException] when the payload does not look like an export.
  Future<({int tagsAdded, int groupsCreated})> importLibraryJson(
    String text,
  ) async {
    final Map<String, dynamic> data;
    final List<({String name, int color, List<String> tags})> entries;
    final List<String> ungrouped;
    try {
      data = jsonDecode(text) as Map<String, dynamic>;
      entries = [
        for (final raw in (data['groups'] as List<dynamic>? ?? const []))
          (
            name: (raw as Map<String, dynamic>)['name'] as String,
            color: raw['color'] as int,
            tags: (raw['tags'] as List<dynamic>? ?? const []).cast<String>(),
          ),
      ];
      ungrouped = (data['ungrouped'] as List<dynamic>? ?? const [])
          .cast<String>();
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('not a tag library export');
    }

    final existing = _commonTags.toSet();
    final incoming = <String>{};
    final newTags = <String>[
      for (final tag in [...entries.expand((e) => e.tags), ...ungrouped])
        if (!existing.contains(tag) && incoming.add(tag)) tag,
    ];
    if (newTags.isNotEmpty) await addCommonTags(newTags);

    var groupsCreated = 0;
    for (final entry in entries) {
      if (entry.name.trim().isEmpty) continue;
      var target = _tagGroups.where((g) => g.name == entry.name).firstOrNull;
      if (target == null) {
        target = await createTagGroup(entry.name, entry.color);
        groupsCreated++;
      }
      if (entry.tags.isNotEmpty) {
        await moveTagsToGroup(entry.tags, target.id);
      }
    }
    return (tagsAdded: newTags.length, groupsCreated: groupsCreated);
  }

  /// Moves [tags] into the group with [groupId] (null = ungrouped). Removes
  /// them from their previous group first — membership is exclusive. Tags not
  /// in the library are ignored.
  Future<void> moveTagsToGroup(List<String> tags, String? groupId) async {
    final library = _commonTags.toSet();
    // De-duplicated, in caller order, restricted to library tags.
    final seen = <String>{};
    final moving = tags
        .where((t) => library.contains(t) && seen.add(t))
        .toList();
    if (moving.isEmpty) return;
    _tagGroups = [
      for (final g in _tagGroups)
        () {
          final kept = g.tags.where((t) => !seen.contains(t)).toList();
          if (g.id == groupId) kept.addAll(moving);
          return g.copyWith(tags: kept);
        }(),
    ];
    await _saveGroups();
  }

  // --- LLM provider profiles (agent assistant) ---

  List<LlmProvider> _llmProviders = [];
  String? _llmActiveProfileId;

  List<LlmProvider> get llmProviders => _llmProviders;
  String? get llmActiveProfileId => _llmActiveProfileId;

  /// Every provider/model pair, flattened into the shape the chat session
  /// and the HTTP clients already speak.
  List<LlmProviderProfile> get llmProfiles => [
    for (final provider in _llmProviders)
      for (final model in provider.models) provider.resolve(model),
  ];

  /// The profile the assistant talks to, or null when none is configured.
  LlmProviderProfile? get activeLlmProfile {
    final profiles = llmProfiles;
    if (profiles.isEmpty) return null;
    final wanted = _llmActiveProfileId;
    if (wanted != null) {
      for (final p in profiles) {
        if (p.id == wanted) return p;
      }
      // Settings written before the tree stored the backend's own id, which
      // is now a provider id; fall back to that provider's first model.
      for (final p in profiles) {
        if (p.id.startsWith('$wanted/')) return p;
      }
    }
    return profiles.first;
  }

  /// The active pair, unflattened. [activeLlmProfile] has already glued the
  /// provider and the model into one name; the assistant's header styles the
  /// two differently and needs them apart again.
  (LlmProvider, LlmModelConfig)? get activeLlmPair {
    final id = activeLlmProfile?.id;
    if (id == null) return null;
    // `resolve` builds the id as '<providerId>/<modelId>', and only the model
    // half is guaranteed slash-free.
    final cut = id.lastIndexOf('/');
    if (cut < 0) return null;
    final providerId = id.substring(0, cut);
    final modelId = id.substring(cut + 1);
    for (final provider in _llmProviders) {
      if (provider.id != providerId) continue;
      for (final model in provider.models) {
        if (model.id == modelId) return (provider, model);
      }
    }
    return null;
  }

  Future<void> updateLlmProviders(List<LlmProvider> providers) async {
    _llmProviders = providers;
    // Keep the active id pointing at a pair that still exists.
    final ids = {for (final p in llmProfiles) p.id};
    if (_llmActiveProfileId != null && !ids.contains(_llmActiveProfileId)) {
      _llmActiveProfileId = ids.isEmpty ? null : ids.first;
      await _settingsService.saveLlmActiveProfileId(_llmActiveProfileId);
    }
    notifyListeners();
    await _settingsService.saveLlmProfilesJson(encodeLlmProviders(providers));
  }

  Future<void> setActiveLlmProfile(String? id) async {
    if (_llmActiveProfileId == id) return;
    _llmActiveProfileId = id;
    notifyListeners();
    await _settingsService.saveLlmActiveProfileId(id);
  }

  // --- Prompt presets (assistant input) ---

  List<PromptPreset> _promptPresets = [];

  /// User-defined prompts, in the order the picker lists them.
  List<PromptPreset> get promptPresets => _promptPresets;

  // Same reason as the tag-group counter: two presets created within one
  // clock tick would otherwise share an id.
  static int _presetIdCounter = 0;

  Future<void> _savePromptPresets() async {
    notifyListeners();
    await _settingsService.saveAgentPromptPresetsJson(
      encodePromptPresets(_promptPresets),
    );
  }

  Future<PromptPreset> createPromptPreset({
    String title = '',
    String content = '',
  }) async {
    final preset = PromptPreset(
      id: '${DateTime.now().microsecondsSinceEpoch}-${_presetIdCounter++}',
      title: title,
      content: content,
    );
    _promptPresets = [..._promptPresets, preset];
    await _savePromptPresets();
    return preset;
  }

  /// Appends [presets], assigning each a fresh local id.
  ///
  /// One save for the whole batch — the data importer restores them by the
  /// dozen, and [createPromptPreset] would write the preference once per entry.
  Future<void> addPromptPresets(Iterable<PromptPreset> presets) async {
    final added = [
      for (final preset in presets)
        PromptPreset(
          id: '${DateTime.now().microsecondsSinceEpoch}-${_presetIdCounter++}',
          title: preset.title,
          content: preset.content,
        ),
    ];
    if (added.isEmpty) return;
    _promptPresets = [..._promptPresets, ...added];
    await _savePromptPresets();
  }

  Future<void> updatePromptPreset(
    String id, {
    String? title,
    String? content,
  }) async {
    _promptPresets = [
      for (final p in _promptPresets)
        p.id == id ? p.copyWith(title: title, content: content) : p,
    ];
    await _savePromptPresets();
  }

  Future<void> deletePromptPreset(String id) async {
    _promptPresets = _promptPresets.where((p) => p.id != id).toList();
    await _savePromptPresets();
  }

  /// Moves the preset with [id] by [delta] steps, clamped at the ends.
  Future<void> reorderPromptPreset(String id, int delta) async {
    final index = _promptPresets.indexWhere((p) => p.id == id);
    if (index < 0) return;
    final target = (index + delta).clamp(0, _promptPresets.length - 1);
    if (target == index) return;
    final next = [..._promptPresets];
    next.insert(target, next.removeAt(index));
    _promptPresets = next;
    await _savePromptPresets();
  }

  // --- Character merge rules (assistant, phase A) ---

  List<CharacterMergeRules> _mergeRuleSets = [];

  /// Saved rule sets, newest first.
  List<CharacterMergeRules> get mergeRuleSets => _mergeRuleSets;

  /// Kept small deliberately: these are working artifacts of one dataset, and
  /// there is no management UI for them yet — an unbounded list would only
  /// grow a preference nobody can prune.
  static const int kMaxMergeRuleSets = 20;

  static int _mergeRulesIdCounter = 0;

  /// Stores [rules] and returns them with their assigned id. A rule set whose
  /// character name matches an existing one replaces it rather than piling
  /// up: re-running the skill after fixing the sheet is the normal case.
  Future<CharacterMergeRules> saveMergeRules(CharacterMergeRules rules) async {
    final stored = rules.withId(
      '${DateTime.now().microsecondsSinceEpoch}-${_mergeRulesIdCounter++}',
    );
    final name = stored.character.trim().toLowerCase();
    final rest = [
      for (final r in _mergeRuleSets)
        if (name.isEmpty || r.character.trim().toLowerCase() != name) r,
    ];
    _mergeRuleSets = [stored, ...rest].take(kMaxMergeRuleSets).toList();
    notifyListeners();
    await _settingsService.saveAgentMergeRulesJson(
      encodeMergeRules(_mergeRuleSets),
    );
    return stored;
  }

  Future<void> deleteMergeRules(String id) async {
    final next = _mergeRuleSets.where((r) => r.id != id).toList();
    if (next.length == _mergeRuleSets.length) return;
    _mergeRuleSets = next;
    notifyListeners();
    await _settingsService.saveAgentMergeRulesJson(
      encodeMergeRules(_mergeRuleSets),
    );
  }

  /// Whether agent write tools require user confirmation before running.
  bool _agentConfirmWrites = true;
  bool get agentConfirmWrites => _agentConfirmWrites;

  Future<void> updateAgentConfirmWrites(bool value) async {
    if (_agentConfirmWrites == value) return;
    _agentConfirmWrites = value;
    notifyListeners();
    await _settingsService.saveAgentConfirmWrites(value);
  }

  /// Cumulative token budget for one assistant conversation; 0 = no cap.
  /// Applies to the next conversation, not one already running.
  int _agentSessionTokenCap = 1000000;
  int get agentSessionTokenCap => _agentSessionTokenCap;

  Future<void> updateAgentSessionTokenCap(int value) async {
    final next = value < 0 ? 0 : value;
    if (_agentSessionTokenCap == next) return;
    _agentSessionTokenCap = next;
    notifyListeners();
    await _settingsService.saveAgentSessionTokenCap(next);
  }

  /// Which optional assistant tool groups are handed to the model. Applies to
  /// the next conversation, not one already running — the registry is fixed
  /// when a session is built.
  Set<AgentToolPack> _agentToolPacks = AgentToolPack.defaults;
  Set<AgentToolPack> get agentToolPacks => _agentToolPacks;

  bool isAgentToolPackEnabled(AgentToolPack pack) =>
      _agentToolPacks.contains(pack);

  Future<void> updateAgentToolPack(AgentToolPack pack, bool enabled) async {
    if (_agentToolPacks.contains(pack) == enabled) return;
    _agentToolPacks = {
      for (final p in AgentToolPack.values)
        if (p == pack ? enabled : _agentToolPacks.contains(p)) p,
    };
    notifyListeners();
    await _settingsService.saveAgentToolPacks([
      for (final p in _agentToolPacks) p.id,
    ]);
  }

  // --- Other states remain unchanged ---
  Future<void> loadSettings() async {
    _locale = await _settingsService.loadLocale();
    _fontChoice = AppFontChoiceX.fromId(
      await _settingsService.loadFontChoice(),
    );
    _tagGlossDisplay = TagGlossDisplay.fromId(
      await _settingsService.loadTagGlossDisplay(),
    );
    _themeMode = await _settingsService.loadThemeMode();
    _accentChoice = AppAccentChoice.fromId(
      await _settingsService.loadAccentChoice(),
    );
    _crossAxisCount = await _settingsService.loadCrossAxisCount();
    _thumbnailFill = await _settingsService.loadThumbnailFill();
    _includeSubdirectories = await _settingsService.loadIncludeSubdirectories();
    _browsingDirectory = await _settingsService.loadBrowsingDirectory();
    final typesJson = await _settingsService.loadCaptionTypesJson();
    _captionTypes = sanitizeCaptionTypes(
      typesJson != null
          ? decodeCaptionTypes(typesJson)
          // First run on this setting: the legacy single extension becomes
          // the default type, so an existing `.caption` setup keeps working.
          : [
              CaptionType(
                id: CaptionType.defaultId,
                extension: await _settingsService.loadCaptionExtension(),
              ),
            ],
    );
    _activeCaptionTypeId = await _settingsService.loadActiveCaptionTypeId();
    _commonTags = await _settingsService.loadCommonTags();
    _ungroupedTagsCache = null;
    _tagGroups = await _settingsService.loadTagGroups();
    _rebuildTagToGroup();
    _collapsedGroups = (await _settingsService.loadCollapsedTagGroups())
        .toSet();
    _autoSave = await _settingsService.loadAutoSave();
    _llmProviders = decodeLlmProviders(
      await _settingsService.loadLlmProfilesJson() ?? '',
    );
    _llmActiveProfileId = await _settingsService.loadLlmActiveProfileId();
    _agentConfirmWrites = await _settingsService.loadAgentConfirmWrites();
    _agentSessionTokenCap = await _settingsService.loadAgentSessionTokenCap();
    _agentToolPacks = AgentToolPack.decode(
      await _settingsService.loadAgentToolPacks(),
    );
    _promptPresets = decodePromptPresets(
      await _settingsService.loadAgentPromptPresetsJson() ?? '',
    );
    _mergeRuleSets = decodeMergeRules(
      await _settingsService.loadAgentMergeRulesJson() ?? '',
    );
    final (leftWidth, rightWidth) = await _settingsService.loadPanelWidths();
    _leftPanelWidth = leftWidth;
    _rightPanelWidth = rightWidth;
    _centerSplit = await _settingsService.loadCenterSplit();

    notifyListeners();
  }

  late double _leftPanelWidth;
  late double _rightPanelWidth;
  double get leftPanelWidth => _leftPanelWidth;
  double get rightPanelWidth => _rightPanelWidth;

  /// Called on drag end (not per pixel) so preferences are written once per
  /// resize gesture.
  Future<void> updatePanelWidths(double left, double right) async {
    if (_leftPanelWidth == left && _rightPanelWidth == right) return;
    _leftPanelWidth = left;
    _rightPanelWidth = right;
    notifyListeners();
    await _settingsService.savePanelWidths(left, right);
  }

  late double _centerSplit;

  /// Fraction of the center column's height taken by the preview pane.
  double get centerSplit => _centerSplit;

  /// Called on drag end (not per pixel), matching [updatePanelWidths].
  Future<void> updateCenterSplit(double value) async {
    if (_centerSplit == value) return;
    _centerSplit = value;
    notifyListeners();
    await _settingsService.saveCenterSplit(value);
  }

  late bool _autoSave;
  bool get autoSave => _autoSave;

  Future<void> updateAutoSave(bool value) async {
    if (_autoSave == value) return;
    _autoSave = value;
    notifyListeners();
    await _settingsService.saveAutoSave(value);
  }

  /// The workbench closes the active dataset before the directory and
  /// caption preferences are cleared. A failed save must keep both intact.
  Future<bool> Function()? beforeSettingsReset;
  bool _resetting = false;

  Future<bool> resetSettings() async {
    if (_resetting) return false;
    _resetting = true;
    try {
      if (await beforeSettingsReset?.call() == false) return false;
      _pendingCaptionChoice = null;
      await _settingsService.resetSettings();
      await loadSettings();
      return true;
    } finally {
      _resetting = false;
    }
  }

  // --- Caption types ---
  //
  // A dataset can carry several caption flavors side by side (`.txt` with
  // WD14 tags, `.ntxt` with prose…). The app operates on exactly one at a
  // time; [captionExtension] is the single point everything downstream
  // (scanning, the editor, the agent) reads.

  late List<CaptionType> _captionTypes;
  String? _activeCaptionTypeId;

  /// Every configured type, default first ([sanitizeCaptionTypes] invariant).
  List<CaptionType> get captionTypes => _captionTypes;

  /// The types the navigator switcher and the assistant's variant tools see.
  List<CaptionType> get enabledCaptionTypes =>
      _captionTypes.where((t) => t.enabled).toList();

  /// The type the whole app currently reads and writes. An id pointing at a
  /// disabled or deleted type silently falls back to the default type.
  CaptionType get activeCaptionType => _activeTypeFor(_captionTypes);

  CaptionType _activeTypeFor(List<CaptionType> types) {
    for (final t in types) {
      if (t.id == _activeCaptionTypeId && t.enabled) return t;
    }
    return types.first;
  }

  /// The workbench saves pending edits before the picker or settings change
  /// the caption target. A refused switch must not reach preferences either.
  Future<bool> Function(CaptionType next)? beforeCaptionTypeChange;

  /// Caption file suffix of the active type.
  String get captionExtension => activeCaptionType.extension;

  /// The active type's caption format (tags, JSON or prose).
  CaptionFormat get captionFormat => activeCaptionType.format;

  Future<bool> updateCaptionTypes(List<CaptionType> types) async {
    if (_resetting) return false;
    final sanitized = sanitizeCaptionTypes(types);
    final next = _activeTypeFor(sanitized);
    if ((_pendingCaptionChoice != null ||
            next.extension != captionExtension ||
            next.format != captionFormat) &&
        !await _prepareCaptionChoice(next)) {
      return false;
    }
    _captionTypes = sanitized;
    notifyListeners();
    await _settingsService.saveCaptionTypesJson(
      encodeCaptionTypes(_captionTypes),
    );
    // Mirror the default type into the legacy key for older builds.
    await _settingsService.saveCaptionExtension(_captionTypes.first.extension);
    return true;
  }

  Object? _pendingCaptionChoice;

  Future<bool> _prepareCaptionChoice(CaptionType next) async {
    final choice = _pendingCaptionChoice = Object();
    try {
      final accepted = await beforeCaptionTypeChange?.call(next);
      return accepted != false && _pendingCaptionChoice == choice;
    } finally {
      if (_pendingCaptionChoice == choice) _pendingCaptionChoice = null;
    }
  }

  Future<void> setActiveCaptionType(String id) async {
    // The picker still shows the old type while its successor is scanning.
    // Selecting it again is a new request, not a no-op.
    if (_resetting ||
        (_activeCaptionTypeId == id && _pendingCaptionChoice == null)) {
      return;
    }
    final next = _captionTypes
        .where((t) => t.id == id && t.enabled)
        .firstOrNull;
    if (next == null || !await _prepareCaptionChoice(next)) return;
    _activeCaptionTypeId = id;
    notifyListeners();
    await _settingsService.saveActiveCaptionTypeId(
      id == CaptionType.defaultId ? null : id,
    );
  }

  late int _crossAxisCount;
  int get crossAxisCount => _crossAxisCount;

  late bool _includeSubdirectories;
  bool get includeSubdirectories => _includeSubdirectories;

  String? _browsingDirectory;
  String? get browsingDirectory => _browsingDirectory;

  Future<void> updateCrossAxisCount(int count) async {
    if (_crossAxisCount == count) return;
    _crossAxisCount = count;
    notifyListeners();
    await _settingsService.saveCrossAxisCount(count);
  }

  /// How gallery thumbnails render: true crops to fill the cell (cover),
  /// false letterboxes the whole image (contain).
  late bool _thumbnailFill;
  bool get thumbnailFill => _thumbnailFill;

  Future<void> updateThumbnailFill(bool value) async {
    if (_thumbnailFill == value) return;
    _thumbnailFill = value;
    notifyListeners();
    await _settingsService.saveThumbnailFill(value);
  }

  Future<void> updateIncludeSubdirectories(bool value) async {
    if (_includeSubdirectories == value) return;
    _includeSubdirectories = value;
    notifyListeners();
    await _settingsService.saveIncludeSubdirectories(value);
  }

  Future<void> setBrowsingDirectory(String? path) async {
    if (_browsingDirectory == path) return;
    _browsingDirectory = path;
    notifyListeners();
    await _settingsService.saveBrowsingDirectory(path);
  }

  // 非 late：字体服务的监听器可能在 loadSettings 完成前触发。
  AppFontChoice _fontChoice = AppFontChoice.system;
  AppFontChoice get fontChoice => _fontChoice;

  /// 传给 ThemeData 的字体家族名；系统字体或所选字体尚未注册时为 null。
  String? get uiFontFamily => fontService.familyFor(_fontChoice);

  /// 只负责记录选择并持久化——下载/注册由设置页先行完成。
  Future<void> updateFontChoice(AppFontChoice choice) async {
    if (_fontChoice == choice) return;
    _fontChoice = choice;
    _lastFontFamily = fontService.familyFor(choice);
    notifyListeners();
    await _settingsService.saveFontChoice(choice.id);
  }

  late Locale _locale;
  Locale get currentLocale => _locale;

  Future<void> updateLocale(Locale locale) async {
    if (_locale == locale) return;
    _locale = locale;
    notifyListeners();
    // One glossary per language: switching languages switches the whole set
    // rather than falling back to the previous one. The scope picks the new
    // one up when the load notifies, so the UI is never blocked on it.
    await _settingsService.saveLocale(locale);
    await tagTranslations.load(locale.languageCode);
  }

  /// How much of a tag's translation the chips show.
  // Not late: read by the gloss scope, which can build before loadSettings
  // has run on a cold start.
  TagGlossDisplay _tagGlossDisplay = TagGlossDisplay.inline;
  TagGlossDisplay get tagGlossDisplay => _tagGlossDisplay;

  Future<void> updateTagGlossDisplay(TagGlossDisplay value) async {
    if (_tagGlossDisplay == value) return;
    _tagGlossDisplay = value;
    notifyListeners();
    await _settingsService.saveTagGlossDisplay(value.id);
  }

  late ThemeMode _themeMode;
  ThemeMode get currentThemeMode => _themeMode;

  Future<void> updateThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _settingsService.saveThemeMode(mode);
  }

  // 非 late：与字体一样，理论上可能在 loadSettings 完成前被读到。
  AppAccentChoice _accentChoice = AppAccentChoice.teal;
  AppAccentChoice get accentChoice => _accentChoice;

  Future<void> updateAccentChoice(AppAccentChoice choice) async {
    if (_accentChoice == choice) return;
    _accentChoice = choice;
    notifyListeners();
    await _settingsService.saveAccentChoice(choice.id);
  }

  String? _cachePath;
  String? get cachePath => _cachePath;

  String? _outputDirectory;
  String? get outputDirectory => _outputDirectory;

  void setCachePath(String path) {
    _cachePath = path;
    notifyListeners();
  }

  void setOutputDirectory(String path) {
    _outputDirectory = path;
    notifyListeners();
  }
}
