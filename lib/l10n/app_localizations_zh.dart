// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => '数据集训练工具';

  @override
  String get datasetLocation => '数据集位置';

  @override
  String get editor => '编辑器';

  @override
  String get settings => '设置';

  @override
  String get toggleTheme => '切换主题';

  @override
  String get editorView => '编辑器视图';

  @override
  String get settingsView => '设置视图';

  @override
  String get language => '语言';

  @override
  String get captionTypesTitle => 'Caption 类型';

  @override
  String get captionTypesDesc => '同一张图可维护多套标注文件，启用的类型会出现在图库与编辑器的切换栏';

  @override
  String get captionTypeName => '名称';

  @override
  String get captionTypeNameHint => '未命名类型';

  @override
  String get captionTypeFormat => '格式';

  @override
  String get captionTypeExtension => '扩展名';

  @override
  String get captionTypeAdd => '添加类型';

  @override
  String get captionTypeEnabled => '启用';

  @override
  String get captionTypeDefaultBadge => '默认';

  @override
  String get captionTypeDefaultHint => '默认类型始终启用';

  @override
  String get captionTypeRules => '扩展名需唯一 · 默认类型不可停用或删除';

  @override
  String get captionTypeFormatTooltip =>
      '格式：决定该类型标注文件的解析方式——逗号分隔标签、标签加句末自然语言、JSON 文档或自然语言句子';

  @override
  String get captionTypeFormatTags => 'WD14 标签';

  @override
  String get captionTypeFormatTagsDesc => '逗号分隔 · 可编辑标签卡片';

  @override
  String get captionTypeFormatAnimaTag => 'Anima Tag';

  @override
  String get captionTypeFormatAnimaTagDesc => '标签在前 · 句号后接自然语言';

  @override
  String get captionTypeFormatJson => 'Anima JSON';

  @override
  String get captionTypeFormatJsonDesc => '结构化文档 · 标签视图只读';

  @override
  String get captionTypeFormatNl => '自然语言';

  @override
  String get captionTypeFormatNlDesc => '整段文本 · 按句断词';

  @override
  String get captionTypeDuplicate => '该扩展名已被其他 Caption 类型使用';

  @override
  String get captionTypeInvalid => '不是可用的标注文件扩展名';

  @override
  String get captionTypePickerTooltip =>
      '切换 Caption 类型。编辑器、批量改标与 AI 助手都将读写该类型的标注文件。';

  @override
  String get resetSettings => '重置所有设置';

  @override
  String get resetSettingsConfirmationTitle => '确认重置';

  @override
  String get resetSettingsConfirmationContent =>
      '重置所有设置并清空常用标签库？程序会先保存待写入的字幕并关闭当前数据集。此操作无法撤销。';

  @override
  String get cancel => '取消';

  @override
  String get done => '完成';

  @override
  String get confirm => '确认';

  @override
  String get save => '保存';

  @override
  String get commonTags => '常用标签';

  @override
  String get import => '导入/替换';

  @override
  String get newTags => '新标签 (点击添加)';

  @override
  String get importTagsTitle => '导入/替换常用标签';

  @override
  String get importTagsContent => '在此处粘贴以逗号分隔的标签。这将会替换所有现有的常用标签。';

  @override
  String get add => '添加';

  @override
  String get delete => '删除';

  @override
  String get addTagsTitle => '添加常用标签';

  @override
  String get addTagsContent => '在此处粘贴以逗号分隔的标签，以添加到现有列表。';

  @override
  String get imageTags => '图片标签';

  @override
  String get searchFilenameHint => '搜索文件名';

  @override
  String get subdirAll => '全部子目录';

  @override
  String get subdirRoot => '根目录';

  @override
  String get subdirPickerTooltip => '切换子目录。所选目录同时决定标签统计、批量改标与 AI 助手的作用范围。';

  @override
  String subdirScopeNotice(String name) {
    return '作用范围：$name';
  }

  @override
  String get subdirScopeClearTooltip => '恢复为整个数据集';

  @override
  String get filterAll => '全部';

  @override
  String get filterUntagged => '未打标';

  @override
  String get filterTagged => '已打标';

  @override
  String columnsCount(int count) {
    return '$count 列';
  }

  @override
  String get openFolder => '打开文件夹';

  @override
  String get refresh => '刷新';

  @override
  String get thumbFitTooltip => '缩略图完整显示整张图';

  @override
  String get thumbFillTooltip => '缩略图裁切填满格子';

  @override
  String get noImagesFound => '还没有图片，打开一个文件夹开始。';

  @override
  String get noMatches => '没有符合当前筛选条件的图片。';

  @override
  String scanError(String error) {
    return '扫描目录失败：$error';
  }

  @override
  String get noDatasetOpen => '未打开文件夹';

  @override
  String imageCountShort(int count) {
    return '$count 张';
  }

  @override
  String tagCountShort(int count) {
    return '$count 标签';
  }

  @override
  String get selectImageHint => '在左侧素材面板选择一张图片。';

  @override
  String get previousImage => '上一张';

  @override
  String get nextImage => '下一张';

  @override
  String get fitToWindow => '适应窗口';

  @override
  String get zoomIn => '放大';

  @override
  String get zoomOut => '缩小';

  @override
  String get openInNewWindow => '在独立窗口打开';

  @override
  String get textTab => '文本';

  @override
  String get tagsTab => '标签';

  @override
  String get jsonTab => 'JSON';

  @override
  String get sentencesTab => '句子';

  @override
  String get captionJsonEmpty => '还没有 caption。';

  @override
  String captionJsonInvalid(String error) {
    return 'JSON 无法解析——$error';
  }

  @override
  String tagCount(int count) {
    return '$count 个标签';
  }

  @override
  String savedAt(String time) {
    return '已保存 $time';
  }

  @override
  String get unsavedChanges => '未保存的更改';

  @override
  String get savingNow => '保存中';

  @override
  String get batchUnverifiedEmpty => '服务器未返回可验证的标签预测，已保留原标注。';

  @override
  String get captionReadFailed => '无法读取字幕。重新加载成功前无法编辑。';

  @override
  String get batchSharedCaption => '多张图片共用同一个字幕文件，已跳过该文件的自动写入。';

  @override
  String get undoConflictHint => '部分字幕已被修改，未覆盖这些文件。';

  @override
  String get saveFailed => '保存失败';

  @override
  String get captionHint => '在这里编写 caption，标签之间用逗号分隔';

  @override
  String get captionHintProse => '在这里编写描述，用完整的句子';

  @override
  String get addTagHint => '输入标签后按回车添加';

  @override
  String get noTagsYet => '还没有标签。';

  @override
  String get editTagTitle => '编辑标签';

  @override
  String get addSentenceHint => '输入一句话后按回车添加';

  @override
  String get noSentencesYet => '还没有描述。';

  @override
  String get editSentenceTitle => '编辑句子';

  @override
  String sentenceCount(int count) {
    return '$count 句';
  }

  @override
  String get captionDescriptionLabel => '自然语言描述';

  @override
  String get captionDescriptionHint => '一两句对画面的描述，接在标签之后';

  @override
  String get captionDescriptionTooltip =>
      'Anima Tag 的自然语言部分：写在最后一个标签和句号之后，不会被拆成标签，且恒定排在最末。';

  @override
  String get tagSortModeTooltip => '排序模式：直接拖动标签排序';

  @override
  String get tagAnchorHolderTooltip => '设为插入锚点：新标签将插入到该标签之后（[ / ] 移动，再次点击取消）';

  @override
  String anchorStatusLabel(String tag) {
    return '插入锚：$tag';
  }

  @override
  String get anchorClearTooltip => '新标签插入到该标签之后；点击清除锚点（恢复末尾追加）';

  @override
  String get aiInterrogateButton => 'AI 识别';

  @override
  String get aiInterrogating => '识别中…';

  @override
  String get aiDescribeButton => 'AI 描述';

  @override
  String get aiDescribing => '描述中…';

  @override
  String get aiParamsTitle => 'AI 识别参数';

  @override
  String get aiServerUrl => '服务地址';

  @override
  String get aiModelLabel => '模型';

  @override
  String get aiNoModels => '暂无模型，点击刷新获取';

  @override
  String get aiRefreshModels => '刷新模型列表';

  @override
  String get aiModelGroupTag => '标签模型 · Danbooru 标签风';

  @override
  String get aiModelGroupCaption => '自然语言描述';

  @override
  String aiModelLegacyGroup(Object count) {
    return '旧版模型 ($count)';
  }

  @override
  String get aiModelFilterHint => '筛选模型…';

  @override
  String get aiModelFilterNoMatch => '没有匹配的模型';

  @override
  String get aiBadgeRecommended => '推荐';

  @override
  String get aiBadgeUncensored => '无审查';

  @override
  String get aiVramFootnote => '显存为估算值，黄色表示需求较高。';

  @override
  String get aiThresholdCaptionNote => '当前模型输出自然语言描述，阈值不生效。';

  @override
  String get aiThresholdLabel => '阈值';

  @override
  String get aiUseModelDefault => '模型默认';

  @override
  String get aiThresholdDesc => '阈值越低，识别出的标签越多。';

  @override
  String get aiIgnoreTagsLabel => '忽略标签';

  @override
  String get aiIgnoreTagsDesc => '逗号分隔，这些标签不会出现在识别结果中。';

  @override
  String get aiUnderscoreToSpaces => '下划线转空格';

  @override
  String get aiEscapeParentheses => '转义括号 \\( \\)';

  @override
  String get aiConnecting => '连接中';

  @override
  String get aiConnectionOk => '服务已连接';

  @override
  String get aiConnectionFail => '无法连接';

  @override
  String get aiConnectionUnknown => '未知';

  @override
  String get aiCurrentTagsHeader => '当前标签';

  @override
  String get aiResultHeader => 'AI 识别结果';

  @override
  String aiMissingCount(int count) {
    return '$count 个 AI 未识别';
  }

  @override
  String aiNewCount(int count) {
    return '新建议 $count';
  }

  @override
  String get aiShowNewOnly => '仅新建议';

  @override
  String get aiLegendNew => '新建议（点击添加）';

  @override
  String get aiLegendMissing => 'AI 未识别';

  @override
  String get aiLegendMatched => '已匹配';

  @override
  String aiAddAllNew(int count) {
    return '添加全部新建议 ($count)';
  }

  @override
  String get aiRerun => '重新识别';

  @override
  String get aiExitCompare => '退出对比';

  @override
  String compareModeCapsule(int count) {
    return '对比模式 · $count 张有结果';
  }

  @override
  String get compareModeHint => '逐个接受 / 拒绝 AI 结果';

  @override
  String get compareModeExitGlobal => '全局退出对比';

  @override
  String compareBadgePending(int count) {
    return '待审 $count';
  }

  @override
  String get compareBadgeReviewed => '已审';

  @override
  String get aiExitCompareTooltip => '退出对比模式（对所有图片生效）';

  @override
  String get aiNoResultYet => '本图还没有识别结果。';

  @override
  String get aiFirstRunHint => '首次使用某个模型需要下载，可能较慢。';

  @override
  String get aiNoModelSelected => '未选择模型，请检查 AI 识别参数。';

  @override
  String get aiCaptionModelRequired => '当前模型输出的是标签，不是句子。请选择一个自然语言描述模型。';

  @override
  String get aiTagModelRequired => '当前模型输出的是句子，不是标签。请选择一个打标模型。';

  @override
  String get aiDescribeEmpty => '模型没有返回任何描述。';

  @override
  String aiFailed(String error) {
    return '识别失败：$error';
  }

  @override
  String get batchTagButton => '批量打标';

  @override
  String get batchTagTitle => '批量 AI 打标';

  @override
  String get batchTagParamsHint => '阈值、忽略标签与格式化沿用 AI 打标参数。';

  @override
  String get batchTagOpenParams => 'AI 参数…';

  @override
  String get batchTagModeLabel => '模式';

  @override
  String get batchTagModeAppend => '追加模式';

  @override
  String get batchTagModeOverwrite => '覆盖模式';

  @override
  String get batchTagModeRecognize => '仅识别';

  @override
  String get batchTagModeRecognizeDesc =>
      '只识别并缓存结果，不修改 caption 文件；完成后进入对比模式，可逐张审阅采纳建议。';

  @override
  String get batchTagModeAppendDesc => '把新识别出的标签追加到每张图已有标签之后，不会重复添加。';

  @override
  String get batchTagModeOverwriteDesc => '用 AI 识别结果覆盖每张图的已有标签，可在下方配置要保留的标签。';

  @override
  String get batchTagProseTitle => '批量 AI 描述';

  @override
  String get batchTagProseNote => '当前 caption 类型是散文，本次将对每张图跑自然语言描述模型。';

  @override
  String get batchTagModeAppendProseDesc => '把描述按句追加到每张图已有句子之后，已经有的句子不会重复添加。';

  @override
  String get batchTagModeOverwriteProseDesc => '用描述整段替换每张图的 caption。';

  @override
  String get batchTagJsonUnsupported =>
      '当前 caption 类型是 JSON。批量打标会把整个文档压成一行逗号分隔的标签，因此这里不提供——请改用 AI 助手的 JSON caption 工具。';

  @override
  String get batchTagPreservedLabel => '保留标签';

  @override
  String get batchTagPreservedDesc => '逗号分隔。覆盖时这些已有标签会被保留。';

  @override
  String get batchTagKeepFirstN => '保留前 N 个已有标签';

  @override
  String get batchTagBlacklistLabel => '黑名单';

  @override
  String get batchTagBlacklistDesc => '逗号分隔。这些标签不会被追加。';

  @override
  String batchTagScopeFiltered(Object count) {
    return '仅处理当前筛选的 $count 张';
  }

  @override
  String batchTagTargetCount(Object count) {
    return '将逐张处理 $count 张图片。';
  }

  @override
  String get batchTagStart => '开始';

  @override
  String batchTagRunning(Object completed, Object total) {
    return '批量打标中 $completed/$total';
  }

  @override
  String batchTagProgressCounts(Object changed, Object failed) {
    return '已修改 $changed · 失败 $failed';
  }

  @override
  String get batchTagHide => '后台运行';

  @override
  String get batchTagCancel => '取消任务';

  @override
  String get batchTagCancelling => '正在取消…';

  @override
  String get batchTagInvalidated => '数据集重新扫描，批量任务已中断';

  @override
  String get batchTagCancelled => '批量任务已取消';

  @override
  String get batchTagDoneTitle => '批量打标完成';

  @override
  String get batchTagProseDoneTitle => '批量 AI 描述完成';

  @override
  String batchTagDoneSummary(Object completed, Object changed, Object failed) {
    return '共处理 $completed 张：修改 $changed 张，失败 $failed 张。';
  }

  @override
  String batchTagRecognizeDoneSummary(
    Object completed,
    Object changed,
    Object failed,
  ) {
    return '共处理 $completed 张：识别 $changed 张，失败 $failed 张。';
  }

  @override
  String get batchTagRecognizeDoneHint => '已进入对比模式：切换图片即可逐张审阅 AI 建议。';

  @override
  String get batchTagUndoHint => '可通过顶栏的撤销按钮回退本次修改。';

  @override
  String get batchTagOperationLabel => '批量 AI 打标';

  @override
  String get batchTagProseOperationLabel => '批量 AI 描述';

  @override
  String get rightTabLibrary => '标签库';

  @override
  String get rightTabDataset => '数据集';

  @override
  String get datasetTagsTitle => '数据集标签';

  @override
  String get datasetTagsEmpty => '数据集里还没有标签。';

  @override
  String get datasetTagsHint => '✓ = 当前图片包含，右键打开操作菜单';

  @override
  String get clearTagFilter => '清除标签过滤';

  @override
  String get menuFilterInclude => '仅显示包含此标签的图片';

  @override
  String get menuFilterExclude => '仅显示不包含此标签的图片';

  @override
  String get menuReplaceAppend => '替换 / 追加…';

  @override
  String get menuDeleteGlobal => '从所有图片中删除';

  @override
  String get tagMenuOpenDictionary => '在词典中打开…';

  @override
  String get tagMenuRemoveFromImage => '从当前图移除';

  @override
  String get tagMenuSetAnchor => '设为插入锚点';

  @override
  String get tagMenuClearAnchor => '取消插入锚点';

  @override
  String get tagMenuAddToLibrary => '加入标签库';

  @override
  String get tagMenuApplySuggestion => '应用建议';

  @override
  String get deleteTagConfirmTitle => '全局删除标签';

  @override
  String deleteTagConfirmContent(int count, String tag) {
    return '从 $count 张图片中移除“$tag”？此操作可从顶栏撤销。';
  }

  @override
  String deleteTagConfirmButton(int count) {
    return '删除（$count）';
  }

  @override
  String get datasetTagSortAlphaTooltip => '按字母排序标签';

  @override
  String get datasetReorderMenuLabel => '为所有图片排序标签…';

  @override
  String get datasetReorderDialogTitle => '全局排序标签';

  @override
  String datasetReorderDialogContent(int count) {
    return '将每张图片的标签顺序调整为与此列表一致，影响 $count 张图片。';
  }

  @override
  String get addTagsGlobalTooltip => '为所有图片添加标签…';

  @override
  String get addTagsGlobalTitle => '为所有图片添加标签';

  @override
  String get addTagsPositionLabel => '插入位置';

  @override
  String get addTagsPosHead => '最前';

  @override
  String get addTagsPosTail => '最后';

  @override
  String get addTagsPosIndex => '指定位置';

  @override
  String get addTagsIndexHint => '1 为最前';

  @override
  String addTagsGlobalTargetCount(int count) {
    return '将为 $count 张图片添加标签；图片已有的标签会自动跳过。';
  }

  @override
  String opAddGlobalLabel(String tags) {
    return '添加“$tags”';
  }

  @override
  String get replaceDialogTitle => '替换 / 追加';

  @override
  String get replaceModeReplace => '替换为';

  @override
  String get replaceModeBefore => '在其前插入';

  @override
  String get replaceModeAfter => '在其后插入';

  @override
  String get replaceInputHint => '逗号分隔的标签';

  @override
  String replaceAffectedCount(int count) {
    return '将影响 $count 张图片';
  }

  @override
  String applyCountButton(int count) {
    return '应用（$count）';
  }

  @override
  String get apply => '应用';

  @override
  String filesUpdated(int count) {
    return '已更新 $count 个文件';
  }

  @override
  String get noFilesChanged => '没有需要修改的文件。';

  @override
  String undoFailedRetryHint(int count) {
    return '$count 个文件写入失败——该操作仍留在栈中，再撤销一次可重试这些文件';
  }

  @override
  String filesFailed(int count) {
    return '$count 个文件写入失败';
  }

  @override
  String get filterPanelTitle => '画廊过滤';

  @override
  String filterStatus(int shown, int total) {
    return '过滤中 · 匹配 $shown / $total';
  }

  @override
  String filterMatches(int shown, int total) {
    return '匹配 $shown / $total';
  }

  @override
  String get filterOpAnd => '且';

  @override
  String get filterOpOr => '或';

  @override
  String get filterToggleOpTooltip => '切换整组 且/或';

  @override
  String get filterToggleRoleTooltip => '切换 包含/不含';

  @override
  String get filterRemoveConditionTooltip => '移除条件';

  @override
  String get filterAddTooltip => '添加条件 / 子分组';

  @override
  String get filterAddCondition => '添加条件…';

  @override
  String get filterAddSubgroup => '添加子分组';

  @override
  String get filterDissolveGroupTooltip => '解散分组（子节点上提）';

  @override
  String get filterPickerTitle => '添加过滤条件';

  @override
  String get filterRoleInclude => '包含';

  @override
  String get filterRoleExclude => '不含';

  @override
  String get undo => '撤销';

  @override
  String get redo => '重做';

  @override
  String undoTooltip(String action) {
    return '撤销：$action';
  }

  @override
  String redoTooltip(String action) {
    return '重做：$action';
  }

  @override
  String opDeleteLabel(String tag) {
    return '删除“$tag”';
  }

  @override
  String opReplaceLabel(String tag) {
    return '替换“$tag”';
  }

  @override
  String opInsertLabel(String tag) {
    return '在“$tag”旁追加';
  }

  @override
  String get opReorderLabel => '全局排序标签';

  @override
  String get tagLibraryTitle => '常用标签库';

  @override
  String get filterTagsHint => '筛选标签';

  @override
  String get clickToApplyHint => '单击应用，再次单击移除';

  @override
  String get newTagsSection => '本图新标签';

  @override
  String get addAllToLibrary => '全部入库';

  @override
  String get legendApplied => '已应用';

  @override
  String get legendNotApplied => '未应用';

  @override
  String get legendNew => '新标签';

  @override
  String get removeFromLibrary => '从库中移除';

  @override
  String get libraryEmpty => '标签库是空的，点击加号添加标签。';

  @override
  String get libraryNoMatches => '没有匹配的标签。';

  @override
  String get libraryStatusAll => '全部';

  @override
  String get libraryStatusUsed => '已用';

  @override
  String get libraryStatusUnused => '未用';

  @override
  String get libraryStatusNew => '新';

  @override
  String libraryGroupUsage(int used, int total) {
    return '$used/$total 已用';
  }

  @override
  String get libraryDatasetOnly => '仅包含当前数据集';

  @override
  String libraryDatasetOnlyHidden(int count) {
    return '已隐藏 $count 个库内标签';
  }

  @override
  String libraryMoreTags(int count) {
    return '+$count 更多';
  }

  @override
  String get libraryShowLess => '收起';

  @override
  String get libraryCollapseAllTooltip => '全部折叠';

  @override
  String get libraryExpandAllTooltip => '全部展开';

  @override
  String get libraryBrowseHint => '点击组头折叠 · 组内默认只显示前 2 行';

  @override
  String get libraryUngroupedPending => '待整理';

  @override
  String get moreActionsTooltip => '更多操作';

  @override
  String get importFromFile => '从文件导入…';

  @override
  String get exportLibraryMenu => '导出标签（含分组）…';

  @override
  String get exportGroupsMenu => '仅导出分组…';

  @override
  String get clearLibrary => '清空标签库';

  @override
  String clearLibraryConfirmContent(int count) {
    return '移除全部 $count 个标签？分组将保留。';
  }

  @override
  String importSummary(int tags, int groups) {
    return '已导入 $tags 个标签，新建 $groups 个分组';
  }

  @override
  String importFailedMsg(String error) {
    return '导入失败：$error';
  }

  @override
  String exportedTo(String path) {
    return '已导出：$path';
  }

  @override
  String exportFailedMsg(String error) {
    return '导出失败：$error';
  }

  @override
  String get newGroupTitle => '新建分组';

  @override
  String get editGroupTitle => '编辑分组';

  @override
  String get groupNameHint => '分组名称';

  @override
  String get groupColorLabel => '颜色';

  @override
  String get customColorLabel => '自定义';

  @override
  String get ungroupedSection => '未分组';

  @override
  String get groupEditModeTooltip => '整理模式';

  @override
  String get organizeModeTitle => '整理模式';

  @override
  String get organizeModeDone => '完成';

  @override
  String organizeSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已选 $count 个标签',
      zero: '未选中标签',
    );
    return '$_temp0';
  }

  @override
  String get organizeHint => 'Shift 点击可范围多选 · 拖拽选中标签到任意组头即可移组';

  @override
  String get organizeMoveToGroup => '移至分组';

  @override
  String get organizeMergeInto => '合并为…';

  @override
  String get organizeDelete => '删除';

  @override
  String get organizeDropHere => '拖拽或「移至分组」放入此处';

  @override
  String organizeDeleteConfirm(int count) {
    return '从标签库移除 $count 个标签？';
  }

  @override
  String get mergeTagsTitle => '合并为一个标签';

  @override
  String mergeTagsSources(int count) {
    return '将合并 $count 个标签';
  }

  @override
  String get mergeTagsTargetLabel => '合并后的标签';

  @override
  String get mergeTagsRewriteCaptions => '同时改写数据集标注';

  @override
  String get mergeTagsRewriteHint => '替换当前范围内所有标注里的这些标签，可撤销。';

  @override
  String mergeTagsSummary(String tag, int files) {
    return '已合并为“$tag”，改写 $files 个标注';
  }

  @override
  String opMergeLabel(String tag) {
    return '合并为“$tag”';
  }

  @override
  String get aiGroupButton => 'AI 归组';

  @override
  String get aiGroupTitle => 'AI 归组';

  @override
  String aiGroupRunning(int done, int total) {
    return '正在请求模型… $done/$total';
  }

  @override
  String aiGroupIntro(int count) {
    return 'AI 已给出 $count 条归组建议，逐条确认或全部接受：';
  }

  @override
  String aiGroupAcceptAll(int count) {
    return '全部接受（$count）';
  }

  @override
  String get aiGroupIgnoreAll => '全部忽略';

  @override
  String get aiGroupNewGroupBadge => '新建';

  @override
  String aiGroupSkippedContext(int count) {
    return '因回复空间不足，已跳过 $count 个标签。请缩短释义，或使用上下文窗口更大、输出上限更高的模型。';
  }

  @override
  String get aiGroupEmpty => '模型没有给出可用的归组建议。';

  @override
  String aiGroupNoReply(int failed, int total) {
    return '有 $failed/$total 批模型没有返回任何内容，多半是该模型的最大输出长度太小（思考模型尤其容易占满）。请在设置里调大后重试。';
  }

  @override
  String aiGroupUnreadable(int failed, int total) {
    return '有 $failed/$total 批模型的回复无法解析。可以重试，或换一个模型。';
  }

  @override
  String get aiGroupModelLabel => '模型';

  @override
  String get aiGroupStart => '开始归组';

  @override
  String aiGroupSetupHint(int count) {
    return '将把 $count 个未分组标签交给模型归类。在你接受建议之前不会改动任何东西。';
  }

  @override
  String get aiGroupLogTitle => '执行日志';

  @override
  String aiGroupLogModel(String name) {
    return '模型：$name';
  }

  @override
  String aiGroupLogBatchStart(int index, int total, int size) {
    return '第 $index/$total 批 · $size 个标签 · 请求中…';
  }

  @override
  String aiGroupLogBatchDone(int index, int total, int count) {
    return '第 $index/$total 批 · $count 条归组';
  }

  @override
  String get aiGroupLogBatchEmpty => '模型没有返回任何内容。';

  @override
  String get aiGroupLogBatchTruncated => '回复被输出长度上限截断。';

  @override
  String get aiGroupLogBatchUnreadable => '回复无法解析。';

  @override
  String aiGroupLogDone(int count) {
    return '完成 · 共 $count 条建议';
  }

  @override
  String get aiGroupRetry => '重试';

  @override
  String aiGroupFailed(String error) {
    return 'AI 归组失败：$error';
  }

  @override
  String get aiGroupNoBackend => '请先在设置中配置 AI 后端。';

  @override
  String aiGroupApplied(int count) {
    return '已归组 $count 个标签';
  }

  @override
  String get changeGroupColorTooltip => '修改分组颜色';

  @override
  String get moveGroupUpTooltip => '上移分组';

  @override
  String get moveGroupDownTooltip => '下移分组';

  @override
  String sendToGroup(String name) {
    return '发送到 $name';
  }

  @override
  String get sendToNewGroup => '新建分组并发送…';

  @override
  String get removeFromGroup => '移出分组';

  @override
  String get groupEditSelectAction => '选中';

  @override
  String get groupEditDeselectAction => '取消选中';

  @override
  String get groupEditSelectAllInGroupAction => '全选本组';

  @override
  String get editGroupMenu => '编辑分组…';

  @override
  String get deleteGroupMenu => '删除分组';

  @override
  String deleteGroupConfirmContent(String name) {
    return '删除分组“$name”？组内标签将回到未分组。';
  }

  @override
  String taggedProgress(int tagged, int total) {
    return '已打标 $tagged / $total';
  }

  @override
  String get autoSaveOnStatus => '自动保存已开启';

  @override
  String get autoSaveOffStatus => '自动保存已关闭';

  @override
  String shortcutHints(String mod) {
    return '$mod+S 保存 · $mod+E AI 识别 · $mod+Z 撤销';
  }

  @override
  String get aiServiceConnected => 'AI 服务已连接';

  @override
  String get aiServiceOffline => 'AI 服务未连接';

  @override
  String get navBrowse => '浏览';

  @override
  String get toggleNavigator => '显示 / 隐藏文件导航器';

  @override
  String get toggleInspector => '显示 / 隐藏检查器';

  @override
  String get appearanceSection => '外观';

  @override
  String get datasetSection => '数据集';

  @override
  String get shortcutsSection => '快捷键';

  @override
  String get shortcutsDesc => '工作台的全局键盘快捷键。';

  @override
  String get shortcutFilterLabel => '聚焦标签过滤框';

  @override
  String get shortcutAiTagLabel => '对当前图片 AI 打标';

  @override
  String get shortcutNavigateImagesLabel => '上一张 / 下一张图片';

  @override
  String get shortcutMoveAnchorLabel => '移动插入锚点';

  @override
  String get dangerZone => '危险区';

  @override
  String get languageDesc => '界面显示语言';

  @override
  String get themeTitle => '主题';

  @override
  String get themeDesc => '暗色更适合长时间看图';

  @override
  String get themeLight => '亮色';

  @override
  String get themeDark => '暗色';

  @override
  String get themeSystem => '跟随系统';

  @override
  String get fontTitle => '界面字体';

  @override
  String get fontDesc => '界面显示字体，鸿蒙与小米字体首次使用需下载';

  @override
  String get fontSystem => '系统字体';

  @override
  String get fontHarmony => '鸿蒙字体';

  @override
  String get fontMiSans => '小米字体';

  @override
  String get fontDownloadConfirmTitle => '下载字体';

  @override
  String fontDownloadConfirmContent(String font) {
    return '首次使用$font需要下载官方字体包到应用数据目录，仅需一次。现在下载？';
  }

  @override
  String get fontDownloadAction => '下载';

  @override
  String fontDownloadingTitle(String font) {
    return '正在下载$font…';
  }

  @override
  String fontDownloadFailed(String error) {
    return '字体下载失败：$error';
  }

  @override
  String get includeSubdirsTitle => '默认包含子目录';

  @override
  String get includeSubdirsDesc => '打开目录时递归扫描其下所有子文件夹';

  @override
  String get autoSaveTitle => '自动保存';

  @override
  String get autoSaveDesc => '停止编辑 0.8 秒后自动写入 caption 文件';

  @override
  String get resetDesc => '恢复默认设置，清空常用标签库并关闭当前数据集。';

  @override
  String get resetAction => '重置';

  @override
  String get accentTitle => '主题颜色';

  @override
  String get accentDesc => '主题基色，界面各处的底色、描线与高亮均由它派生';

  @override
  String get accentTeal => '青色';

  @override
  String get accentBlue => '蓝色';

  @override
  String get accentIndigo => '靛蓝';

  @override
  String get accentViolet => '紫色';

  @override
  String get accentRose => '玫红';

  @override
  String get accentGreen => '绿色';

  @override
  String get aboutSection => '关于';

  @override
  String get versionTitle => '版本';

  @override
  String get versionDesc => '当前应用版本';

  @override
  String get licenseTitle => '开源许可';

  @override
  String get sourceCodeTitle => '源代码';

  @override
  String get close => '关闭';

  @override
  String get agentPanelTitle => 'AI 助手';

  @override
  String get agentMinimize => '收起面板';

  @override
  String get agentExpand => '展开面板';

  @override
  String get agentNewSession => '新会话';

  @override
  String get agentStop => '停止';

  @override
  String get agentSend => '发送';

  @override
  String get agentInputHint => '向助手提问，或下达整理数据集的指令…';

  @override
  String get agentNoProfileHint => '尚未配置 LLM 后端。请先到设置中添加一个后端，再使用助手。';

  @override
  String get agentOpenSettings => '打开设置';

  @override
  String get agentRunning => '思考中…';

  @override
  String agentTokensUsed(int count) {
    return '本会话已用 $count tokens';
  }

  @override
  String get agentExpandInput => '放大输入框';

  @override
  String get agentKeyHint => 'Enter 发送 · Shift+Enter 换行';

  @override
  String get agentComposerTitle => '编辑消息';

  @override
  String get agentQuestionTitle => '助手向你提问';

  @override
  String get agentQuestionCustomHint => '输入自定义回答…';

  @override
  String get agentQuestionDismiss => '不回答';

  @override
  String get agentStoppedNotice => '已停止。';

  @override
  String get agentSessionResetNotice => '数据集已切换，会话已重置。';

  @override
  String get agentSwitchProfile => '切换后端';

  @override
  String get agentRetrySettingsChangedNotice =>
      '模型配置已修改或移除，未重试旧请求。请重新发送请求以开启新会话；此前已完成的操作仍然有效。';

  @override
  String agentProfileSwitchedNotice(String name) {
    return '已切换到「$name」，下一条消息将开启新会话，不带上面的上下文。';
  }

  @override
  String get agentErrorTitle => '请求失败';

  @override
  String get agentRetry => '重试';

  @override
  String get agentTurnLimitTitle => '要继续吗？';

  @override
  String agentTurnLimitBody(int count) {
    return '助手为这条请求已经执行了 $count 轮——逐张处理数据集时一张图就是一轮。继续执行，还是到此为止？';
  }

  @override
  String get agentTurnLimitContinue => '继续';

  @override
  String get agentTurnLimitStop => '到此为止';

  @override
  String get agentTurnLimitCustomHint => '继续，并补充说明（可选）…';

  @override
  String agentTurnLimitContinuedNotice(int count) {
    return '已执行 $count 轮，继续。';
  }

  @override
  String get agentTurnLimitStoppedNotice => '已在轮次上限处停止。发条消息可以接着做。';

  @override
  String get agentOutputTruncatedNotice =>
      '这条回复被输出 token 上限截断了。如果经常出现，可到设置里调高模型的最大输出 tokens。';

  @override
  String agentContextCompactedNotice(int count) {
    return '为放进上下文窗口，已折叠 $count 条较早的内容；助手可能不再记得其中细节。';
  }

  @override
  String get agentContextOverBudgetNotice =>
      '即使折叠后，会话仍超出模型的上下文窗口。请求已照常发出，可能失败——建议新开一个会话。';

  @override
  String get agentReasoningLabel => '思考过程';

  @override
  String get agentConfirmTitle => '助手请求修改 caption';

  @override
  String get agentConfirmAllow => '允许';

  @override
  String get agentConfirmAllowAll => '本会话全部允许';

  @override
  String get agentConfirmReject => '拒绝';

  @override
  String get agentTokenCapTitle => '会话用量上限';

  @override
  String get agentTokenCapDesc =>
      '限制每个会话的累计 token 用量，下次新会话生效。单次请求可能压缩历史，最多保留最近 4 张图片。';

  @override
  String get agentTokenCapUnlimited => '不限';

  @override
  String get agentTokenCapNotice => '本会话已用完 token 额度。新开一个会话继续，或到设置里调高上限。';

  @override
  String agentTokensUsedOfCap(int used, int cap) {
    return '本会话已用 $used / $cap tokens';
  }

  @override
  String get agentToolPacksTitle => '助手工具';

  @override
  String get agentToolPacksHint =>
      '助手拿到的每个工具都会在每一轮请求里重发一遍。关掉用不上的，上下文窗口就能多留给正事。改动对下一个会话生效。';

  @override
  String get agentToolPackTagLibraryTitle => '标签库工具';

  @override
  String get agentToolPackTagLibraryDesc =>
      '给标签库分组、增删标签、改名换色。关掉后助手仍能读标签库，但改不了。';

  @override
  String get agentToolPackTranslationTitle => '标签译文工具';

  @override
  String get agentToolPackTranslationDesc =>
      '补标签译文，必要时去 danbooru 查专有名词。关掉后助手会回答自己没有这个工具。';

  @override
  String get agentToolPackMergeRulesTitle => '角色卡合并规则';

  @override
  String get agentToolPackMergeRulesDesc => '从角色标准样本里总结合并规则。只有角色卡那条工作流会用到。';

  @override
  String get agentConfirmWritesTitle => '写操作需确认';

  @override
  String get agentConfirmWritesDesc =>
      '助手改写标注、删除库内标签或分组、应用或撤销图像操作前先询问，已选「本会话全部允许」时除外。标注撤销历史不包含标签库和词典变更。';

  @override
  String get promptPresetsTitle => '预置提示词';

  @override
  String get promptPresetsDesc => '保存常用的提示词，在助手输入框一键插入';

  @override
  String get promptPresetsEmpty => '还没有预置提示词';

  @override
  String get promptPresetsManage => '管理预置提示词…';

  @override
  String get promptPresetAdd => '添加提示词';

  @override
  String get promptPresetNewName => '新提示词';

  @override
  String get promptPresetUntitled => '未命名';

  @override
  String get promptPresetName => '名称';

  @override
  String get promptPresetContent => '提示词内容';

  @override
  String get promptPresetContentHint => '会被插入到助手输入框的文本…';

  @override
  String get promptPresetSelectHint => '在左侧选择一个提示词，或新增一个。';

  @override
  String get promptPresetMoveUp => '上移';

  @override
  String get promptPresetMoveDown => '下移';

  @override
  String get promptPresetDeleteConfirmTitle => '删除提示词';

  @override
  String promptPresetDeleteConfirmContent(String name) {
    return '确定删除“$name”吗？此操作无法撤销。';
  }

  @override
  String get builtinPresetsSection => '内置提示词';

  @override
  String get animaJsonGeneratePresetTitle => 'WD14 标签转 Anima JSON';

  @override
  String get animaJsonGeneratePresetBody =>
      '把当前数据集的 WD14 标签 caption 转换成 Anima 的 JSON caption（AnimaLoraToolkit 简化格式）。\n\n目标字段及顺序：quality（固定值）、count（人数）、character（角色名）、series（作品名）、artist（固定值）、appearance（数组：发型发色、瞳色、体型、服装、饰品等外貌特征）、tags（数组：动作、表情、构图、视角等其余标签，兜底字段）、environment（数组：室内外、天空、光照、场景物件等环境背景）、nl（自然语言描述，先留空字符串）。\n\n步骤：\n1. 用 get_dataset_overview 确认已配置 JSON 格式的 caption 类型；如果没有，停下来提醒我先在 caption 类型设置里添加一个格式为 JSON 的类型，不要继续。\n2. 用 get_tag_stats 拿到全部标签，逐个归类到上述字段，构建 assign 映射；拿不准的不要放进 assign，让它落入 tags 兜底。\n3. 用 convert_captions_to_json 一次完成转换：source 是 WD14 标签所在的 tag 类型，target 是 JSON 类型，unassigned_field 用 tags，quality、artist、nl 用 constants 写固定值（我没在下面给值就用空字符串）。count、character、series 一般声明为 string；若同一张图可能同时出现多个该类标签（比如 1girl 和 1boy 并存），就把该字段声明为 array，避免整图被跳过。已有非空目标文件的图默认跳过，需要重建时加 overwrite。\n4. 完成后报告落入兜底的标签（unassigned_tags_seen），其中明显属于 appearance 或 environment 的，用 restructure_json_captions 补一轮 assign 修正。\n\n不要用 write_caption_file 循环逐图写 JSON。';

  @override
  String get wd14FromAnimaTagPresetTitle => 'Anima Tag 转 WD14 标签';

  @override
  String get wd14FromAnimaTagPresetBody =>
      '把当前数据集的 Anima Tag caption 转回纯 WD14 标签 caption，用于 LoRA 训练。\n\nWD14 是打标器，不是 caption 格式规范，所以没有一套官方字段顺序需要还原。训练脚本和提示词解析器真正要求的是这些：\n- 一行逗号分隔的 danbooru 标签，仅此而已。自然语言那句直接丢掉，不要折算成标签——它留在 Anima Tag 文件里，WD14 文件里不能有。\n- 画师标签不带 @。那个前缀是 Anima 的写法，danbooru 的画师标签就是名字本身。\n- 标签里的括号要用反斜杠转义：hatsune miku (racing) 写成 hatsune miku \\(racing\\)。未转义的括号会被提示词解析器当成权重语法，于是角色变体标签不再是在点名角色，而是在悄悄改权重。\n- 全数据集只用一种拼写风格——要么全下划线，要么全空格，不能混。数据集本来是哪种就保持哪种。\n- 丢掉 Anima 的质量、分级、年份词表：newest、recent、mid、early、old、year 加数字、safe、sensitive、nsfw、explicit、masterpiece、best quality、good quality、normal quality 以及整个 score_ 系列。质量是推理时才加的；被 LoRA 学进去就再也换不掉了。\n- 数据集里若有 meta 标签也一并丢掉：highres、absurdres、commentary、commentary request、translated、annotated、artist name、signature、watermark、username、web address。\n- 如果这个数据集有触发词，它必须排在每条 caption 的最前面。训练器用 keep_tokens 保护开头几个 token、其余打乱，这也是为什么触发词之后的顺序其实无所谓——沿用 Anima 的排序即可，不要另发明一套。\n\n步骤：\n1. 用 get_dataset_overview 说明哪个类型是 Anima Tag 源、哪个是目标 tag 类型。如果没有 tag 格式的类型，停下来提醒我先去 caption 类型设置里加一个，不要继续。\n2. 用 get_tag_stats，在写第一个文件之前先给我两份清单：将要丢掉的全部标签，以及将要改写的全部标签（去掉 @、转义括号、统一拼写风格）。这份清单就是整个转换的全貌，我想一次性核对它，而不是事后去翻几百条 caption。\n3. 然后用 convert_captions_to_tags 一次覆盖全数据集：source 是 Anima Tag 类型，target 是 tag 类型，drop 填第 2 步那份清单，rename 把每个 @画师 映射成不带 @ 的名字，spacing 定死一种拼写风格，parentheses 用 escape，如果我给了触发词就填进 prepend。上面每一条规则都是全数据集级的，所以这是一次调用——不要循环 write_caption_file，不要看图，也不要调打标器。\n4. 把结果读给我听：written、skipped、descriptions_dropped，以及 dropped_tags / renamed_tags 的计数。某条 drop 规则没出现在 dropped_tags 里，说明它一个都没匹配上——先怀疑写错了，而不是认定数据集里本来就没有。\n\n这个数据集的触发词（如果有）：';

  @override
  String get animaTagPresetTitle => 'WD14 标签转 Anima Tag';

  @override
  String get animaTagPresetBody =>
      '把当前数据集的 WD14 标签 caption 转换成 Anima Tag caption——先按官方顺序排一行标签，再跟一个句号，最后接自然语言描述。\n\n顺序，每档一个位置：1 质量（newest、safe）、2 人数（1girl、2boys、no humans）、3 角色、4 作品、5 画师、6 外观（发型发色、瞳色、体型、服装、饰品）、7 标签（动作、表情、构图、视角等其余全部，兜底档）、8 环境（室内外、天空、光照、场景），最后是那句自然语言。画师标签必须带 @ 前缀，没有 @ 的画师标签几乎不起作用。质量只保留 newest 和 safe，其余质量词属于推理时的提示词，不要写进训练 caption。\n\n步骤：\n1. 用 get_dataset_overview 确认存在格式为 animaTag 的 caption 类型；如果没有，停下来提醒我先去 caption 类型设置里加一个，不要继续。说明哪个类型装着 WD14 标签（源）、哪个是 Anima Tag 类型（目标）。\n2. 用 get_tag_stats 拿到全部标签，逐个归入 1-8 档。拿不准的一律放进第 7 档兜底。不要凭空编造角色名、作品名或画师名，只用我在下面给出的、或标签里本来就有的。\n3. 如果 Anima Tag 类型就是当前激活类型（它自己的文件里已经是 WD14 标签），用批量工具整体转换，不要逐图处理：先用一次 edit_captions，rename 把每个画师标签映射到加了 @ 前缀的自己（如 \"某画师\": \"@某画师\"），同时 add 填 newest 和 safe、add_index 设为 0；再跑一次 sort_captions_everywhere，priority 就是 1-8 档按序摊平的列表，unlisted 设为 end。自然语言尾句不算标签，这些工具碰不到它。\n4. 如果 Anima Tag 类型和 WD14 是两个不同的文件，用一次 convert_captions_to_tags 做同样的事：source 是 WD14 类型，target 是 Anima Tag 类型，priority 就是 1-8 档摊平的列表，rename 给每个画师标签补上 @ 前缀，prepend 填 newest 和 safe。不要循环 write_caption_file——排序是全数据集级的规则，不是逐图判断。\n5. 描述句放在最后，前面用句号加空格分隔。只为你真正用 view_image 看过的图写：一到两句，讲清主体、姿态和场景，用平实的散文，句子里不要再堆标签。如果你看不到图，就不写这句并告诉我——没有尾句的 caption 依然是合法的 Anima Tag。\n6. 完成后报告每一档各归入了多少标签，并列出留在兜底档里的全部标签，方便我复核。\n\n我已知的信息——角色：；作品：；画师：';

  @override
  String get animaJsonReorderPresetTitle => '重排 Anima JSON 字段';

  @override
  String get animaJsonReorderPresetBody =>
      '把当前数据集的 Anima JSON caption 重排成标准字段顺序：quality、count、character、series、artist、appearance、tags、environment、nl（即渲染顺序，nl 恒在最后）。\n\n步骤：\n1. 用 inspect_json_captions 查看该 JSON caption 类型实际有哪些键、每个键的标签量和现有键序，以结果为准，不要凭记忆。\n2. 用 restructure_json_captions 一次完成重排：fields 按上面的顺序声明；同名键自动对应，改名或合并用 from；nl 声明为 preserve 原样保留；unassigned_field 用 tags。数据集里另有的键要么用 from 并入对应字段，要么按原名保留、排在 environment 之后 nl 之前。仅当 inspect 显示某键每图至多一个标签时才声明为 string，否则用 array。\n3. 保持 drop_empty 为 false，让所有图的形状一致；需要把某些标签固定在字段内最前时用 tag_priority。\n4. 完成后报告写入/未变/失败数量，以及 unrouted_keys_seen 和 unassigned_tags_seen 的内容。\n\n不要用 write_caption_file 逐图重写。';

  @override
  String get batchTagModeSheet => '标准样本';

  @override
  String get batchTagModeSheetDesc =>
      '按保存的标准样本规则重建每张图的 caption：触发词和固定特征恒定写入，服装只在打标器看见时才写，表情/背景/姿势/景别沿用打标器结果。';

  @override
  String get batchTagRulesLabel => '规则集';

  @override
  String get batchTagRulesHint => '选择一个规则集';

  @override
  String get batchTagRulesUnnamed => '未命名规则集';

  @override
  String get batchTagRulesEmpty => '还没有规则集。先在助手里跑「按标准样本打标」技能，本模式应用的就是它产出的规则。';

  @override
  String batchTagRulesSummary(int identity, int garments, int conflicts) {
    return '$identity 项固定特征 · $garments 件服装 · $conflicts 个恒定删除';
  }

  @override
  String get batchTagEvidenceThreshold => '服装证据阈值';

  @override
  String get batchTagEvidenceThresholdDesc =>
      '刻意低于打标器主阈值：标准样本已经说了角色穿着这些，所以一次微弱的识别更可能是真看见了而不是幻觉。调到主阈值即可关闭这项宽容。';

  @override
  String get batchTagSheetOverwriteWarning =>
      'caption 是重建而非合并，原有标签会被替换。一次撤销可回退整批。';

  @override
  String get mergeRulesApplyHint => '要把规则应用到整个数据集，打开批量打标并选择「标准样本」模式。';

  @override
  String get agentSkillsSection => '内置技能';

  @override
  String get characterSheetSkill => '按标准样本打标…';

  @override
  String get characterSheetTitle => '按标准样本打标';

  @override
  String get characterSheetIntro =>
      '助手会用打标器抽样跑一遍数据集，算出你给的固定标签该怎么和打标器的结果合并，产出一份合并规则供你审阅。这一步不会写入任何 caption。';

  @override
  String get characterSheetName => '规则集名称';

  @override
  String get characterSheetNameHint => '比如角色名';

  @override
  String get characterSheetTrigger => '触发词';

  @override
  String get characterSheetTriggerHint => '会作为每张图 caption 的第一个标签';

  @override
  String get characterSheetIdentity => '固定特征';

  @override
  String get characterSheetIdentityHint => '发色、发型、胸部、瞳色…… 每张图都写';

  @override
  String get characterSheetGarments => '服装';

  @override
  String get characterSheetGarmentsHint => '裙子、手套、鞋靴、配饰…… 只在打标器看见时才写';

  @override
  String get characterSheetExtra => '额外要求（可选）';

  @override
  String get characterSheetExtraHint => '留空则完全按打标器的结果来';

  @override
  String get characterSheetSampleSize => '采样张数';

  @override
  String get characterSheetSampleSizeSuffix => '张';

  @override
  String get characterSheetStart => '开始';

  @override
  String get characterSheetTagsHelp => '一行一个，或用逗号分隔。';

  @override
  String get characterSheetSummaryTitle => '按标准样本打标（规划阶段）';

  @override
  String characterSheetSummarySample(int count) {
    return '采样 $count 张';
  }

  @override
  String get mergeRulesTitle => '合并规则';

  @override
  String mergeRulesSampled(int count) {
    return '基于 $count 张采样';
  }

  @override
  String get mergeRulesTrigger => '触发词';

  @override
  String get mergeRulesIdentity => '恒定写入';

  @override
  String get mergeRulesConflict => '恒定删除';

  @override
  String get mergeRulesGarments => '服装（由打标器结果决定是否写入）';

  @override
  String get mergeRulesPassthrough => '沿用打标器结果';

  @override
  String get mergeRulesNotes => '备注';

  @override
  String get mergeRulesNeverWritten => '采样中没有依据，不会写入';

  @override
  String mergeRulesEvidence(String tags) {
    return '当打标器给出：$tags';
  }

  @override
  String get llmSection => 'AI 助手（LLM）';

  @override
  String get llmActiveProfile => '使用的后端';

  @override
  String get llmActiveProfileDesc => '助手当前对话所使用的 LLM 后端';

  @override
  String get llmNoProfiles => '未配置';

  @override
  String get llmManageProfiles => '后端配置';

  @override
  String get llmManageProfilesDesc => '添加、编辑、测试和删除 LLM 后端配置';

  @override
  String get llmManageAction => '管理';

  @override
  String get llmProfilesTitle => 'LLM 后端';

  @override
  String get llmDetect => '检测';

  @override
  String get llmDetectTitle => '检测端点能力';

  @override
  String get llmDetectIntro =>
      '先读取端点自己公布的信息，再发一次很小的请求让服务端说出自己的上限。在你点击应用之前，不会改动任何设置。';

  @override
  String get llmDetectRun => '开始检测';

  @override
  String get llmDetectRerun => '重新检测';

  @override
  String get llmDetectApply => '应用到设置';

  @override
  String get llmDetectRunning => '检测中…';

  @override
  String get llmDetectStop => '停止';

  @override
  String get llmDetectNothingFound => '端点没有公布上限，也没有在报错中说明。表单里的值保持不变。';

  @override
  String llmDetectFoundContext(int tokens) {
    return '上下文窗口：$tokens tokens';
  }

  @override
  String llmDetectFoundOutput(int tokens) {
    return '最大输出：$tokens tokens';
  }

  @override
  String get llmDetectEvidenceListing => '来自模型列表';

  @override
  String get llmDetectEvidenceBackend => '来自后端自身接口';

  @override
  String get llmDetectEvidenceError => '服务端拒绝请求时自己说明的';

  @override
  String get llmDetectEvidenceMeasured => '实测得到';

  @override
  String get llmDetectStepListing => '模型列表';

  @override
  String get llmDetectStepBackendApi => '后端专有接口';

  @override
  String get llmDetectStepErrorProbe => '上限探针';

  @override
  String get llmDetectStepCalibration => 'Token 标定';

  @override
  String get llmDetectStepTruncation => '静默截断检测';

  @override
  String get llmDetectStatusRunning => '进行中';

  @override
  String get llmDetectStatusDone => '完成';

  @override
  String get llmDetectStatusSkipped => '无结果';

  @override
  String get llmDetectStatusFailed => '失败';

  @override
  String get llmDetectTruncationOption => '同时检测静默截断';

  @override
  String llmDetectTruncationOptionDesc(int tokens) {
    return '发送一次大 prompt，比对服务端回报的 token 数。这是唯一能抓到「接收超长 prompt 却悄悄丢内容」的办法。约消耗 $tokens 输入 tokens。';
  }

  @override
  String llmDetectTruncationDetected(int tokens) {
    return '存在静默截断：服务端接收了 prompt，但只统计到 $tokens tokens。超出部分被丢弃且不报错。';
  }

  @override
  String get llmDetectTruncationNotDetected =>
      '在测试的尺寸下未发现截断。这不等于确认端点没问题——有的服务端回报的是截断前的计数。';

  @override
  String get llmDetectNotes => '诊断信息';

  @override
  String get llmMeasuredBadge => '已检测';

  @override
  String llmMeasuredSummary(String date, String context, String output) {
    return '$date 检测：上下文 $context，最大输出 $output';
  }

  @override
  String get llmMeasuredTruncationWarning => '该端点曾被观察到丢弃超长 prompt 的一部分且不报错。';

  @override
  String get llmProviderLabel => 'PROVIDER';

  @override
  String get llmAddProvider => '添加 Provider';

  @override
  String get llmAddModel => '添加模型';

  @override
  String get llmDeleteModel => '删除模型';

  @override
  String get llmEditProvider => '编辑';

  @override
  String get llmDisplayName => '显示名称';

  @override
  String get llmVisionBadge => '视觉';

  @override
  String llmInheritsFromProvider(String name) {
    return '地址与 Key 由 Provider「$name」提供。';
  }

  @override
  String get llmPricingTitle => '价格（每 Mtoken）';

  @override
  String get llmPricingNote => '仅用于用量统计，不影响请求。';

  @override
  String get llmPriceInput => '输入';

  @override
  String get llmPriceOutput => '输出';

  @override
  String get llmPriceCacheRead => '缓存读';

  @override
  String get llmPriceCacheWrite => '缓存写';

  @override
  String get llmNewProfileName => '新后端';

  @override
  String get llmSelectProfileHint => '在左侧选择一个后端，或新增一个。';

  @override
  String get llmProfileName => '名称';

  @override
  String get llmPreset => '预设';

  @override
  String get llmKindOpenAi => 'OpenAI 兼容';

  @override
  String get llmKindAnthropic => 'Anthropic';

  @override
  String get llmBaseUrl => 'Base URL';

  @override
  String get llmApiKey => 'API Key';

  @override
  String get llmApiKeyPlaintextNote => '以明文保存在本地设置中。更换协议、主机或端口会清除密钥。';

  @override
  String get llmModel => '模型';

  @override
  String get llmContextWindow => '上下文窗口';

  @override
  String get llmMaxOutput => '最大输出';

  @override
  String get llmTemperature => '温度';

  @override
  String get llmSupportsVision => '视觉（多模态）';

  @override
  String get llmSupportsVisionDesc => '模型支持读图时开启；后续版本将解锁看图工具';

  @override
  String get llmFetchModels => '获取模型列表';

  @override
  String get llmNoModelsFound => '服务器未返回任何模型';

  @override
  String get llmTestConnection => '测试连接';

  @override
  String llmTestOk(int ms) {
    return '连接成功（$ms ms）';
  }

  @override
  String llmTestFailed(String error) {
    return '失败：$error';
  }

  @override
  String get llmDeleteConfirmTitle => '删除后端';

  @override
  String llmDeleteConfirmContent(String name) {
    return '确定删除“$name”吗？此操作无法撤销。';
  }

  @override
  String get tagWikiAction => 'Danbooru Wiki';

  @override
  String get tagPostsAction => 'Danbooru 示例图';

  @override
  String get tagWikiTooltip => '打开 Danbooru wiki（F1）';

  @override
  String get tagTranslateAction => '添加译文';

  @override
  String get tagEditTranslation => '编辑译文';

  @override
  String get tagNotInDictionary => '词典中未收录';

  @override
  String tagPostCount(int count) {
    return 'Danbooru 上有 $count 张图';
  }

  @override
  String tagSuggestionAlias(String alias) {
    return '别名：$alias';
  }

  @override
  String tagSuggestionLocalUsed(int count) {
    return '本地标签 · 数据集中 $count 张图在用';
  }

  @override
  String get tagSuggestionLocalLibrary => '本地标签 · 来自标签库';

  @override
  String get tagSuggestionCustom => '手动添加';

  @override
  String tagNotInDictionaryUsed(int count) {
    return '词典中未收录 · 数据集中 $count 张图在用';
  }

  @override
  String get tagDictionaryTitle => '标签词典';

  @override
  String get tagDictionaryDesc => '在标注编辑器里输入标签时提供 Danbooru 标签建议';

  @override
  String get tagDictionaryStatusLoading => '加载中…';

  @override
  String tagDictionaryStatusBundled(int count) {
    return '内置 · $count 条';
  }

  @override
  String tagDictionaryStatusFull(int count) {
    return '完整 · $count 条';
  }

  @override
  String get tagDictionaryFullTitle => '完整 Danbooru 词典';

  @override
  String get tagDictionaryFullDesc => '下载按热度排序的前 10 万条标签，含别名、画师与作品分类（约 3.5 MB）';

  @override
  String get tagDictionaryDownloadAction => '下载';

  @override
  String get tagDictionaryRemoveAction => '删除';

  @override
  String get tagDictionaryDownloading => '下载中…';

  @override
  String tagDictionaryDownloadFailed(String error) {
    return '下载失败：$error';
  }

  @override
  String get tagGlossTitle => '标签翻译';

  @override
  String get tagGlossDesc => '在标签旁显示当前界面语言的译文。仅用于显示，不会写入 caption 文件';

  @override
  String get tagGlossModeOff => '关闭';

  @override
  String get tagGlossModeInline => '显示在标签旁';

  @override
  String get tagGlossModeTooltip => '仅悬浮显示';

  @override
  String get tagDictionaryManageTitle => '编辑词典';

  @override
  String get tagDictionaryManageDesc => '翻译标签、添加 Danbooru 没有的标签、导入或导出译文';

  @override
  String get tagDictionaryOpenAction => '打开词典';

  @override
  String get dictManagerTitle => '标签词典';

  @override
  String dictManagerCounts(
    String locale,
    int builtin,
    int custom,
    int translated,
  ) {
    return '$locale · 内置 $builtin 条，自定义 $custom 条，已翻译 $translated 条';
  }

  @override
  String dictGlossaryError(String message) {
    return '译文文件读取失败：$message';
  }

  @override
  String get dictSearchHint => '搜索标签或译文';

  @override
  String get dictGlossaryEmpty => '还没有任何译文。搜索一个标签就能给它加翻译。';

  @override
  String get dictNoResults => '没有匹配的标签或译文';

  @override
  String get dictSelectHint => '在左侧选一个标签来翻译。';

  @override
  String get dictTranslationLabel => '译文';

  @override
  String get dictTranslationHint => '界面上显示在标签旁边';

  @override
  String get dictNoteLabel => '注释';

  @override
  String get dictNoteHint => '译文本身不够清楚时，说明这个标签到底指什么';

  @override
  String get dictDeleteHint => '留空不会保存；要删除译文请用下方的按钮。';

  @override
  String get dictDeleteTranslationAction => '删除译文';

  @override
  String dictDeleteTranslationConfirm(String tag) {
    return '删除「$tag」的译文？该标签会恢复显示原文。';
  }

  @override
  String dictRemoveCustomConfirm(String tag) {
    return '把「$tag」从词典中移除？它将不再出现在自动补全里；已填写的译文会保留。';
  }

  @override
  String get dictCustomBadge => '自定义';

  @override
  String get dictOrphanBadge => '词典无此标签';

  @override
  String dictCategoryAndCount(String category, int count) {
    return '$category · $count 张投稿';
  }

  @override
  String get dictCategoryGeneral => '通用';

  @override
  String get dictCategoryArtist => '画师';

  @override
  String get dictCategoryCopyright => '作品';

  @override
  String get dictCategoryCharacter => '角色';

  @override
  String get dictCategoryMeta => '元信息';

  @override
  String get dictSourceManual => '手动填写';

  @override
  String get dictSourceLlm => '来自 AI 助手';

  @override
  String get dictSourceDanbooru => '来自 Danbooru wiki';

  @override
  String get dictRemoveCustomAction => '从词典移除';

  @override
  String get dictAddTagNameLabel => '标签名';

  @override
  String get dictAddTagNameHint => '用 Danbooru 拼法，例如 my_character_(oc)';

  @override
  String get dictAddTagCategoryLabel => '分类';

  @override
  String dictAddTagExists(String tag) {
    return '词典里已经有「$tag」了';
  }

  @override
  String get dictImportAction => '导入';

  @override
  String get dictExportAction => '导出';

  @override
  String dictImportSummary(int written, int skipped) {
    return '导入 $written 条译文，跳过 $skipped 条';
  }

  @override
  String get dictClearAiAction => '清除 AI 译文';

  @override
  String get dictClearAiTitle => '清除 AI 译文';

  @override
  String dictClearAiConfirm(int count) {
    return '删除 AI 助手生成的 $count 条译文？手动填写的会保留。';
  }

  @override
  String dictClearAiDone(int count) {
    return '已删除 $count 条译文';
  }

  @override
  String get dictClearAiNone => '没有 AI 译文需要清除';

  @override
  String get dictFooterHint => '每种界面语言各有一份译文 · 自定义标签与译文只保存在本机';

  @override
  String get dictOpenTooltip => '打开标签词典';

  @override
  String get dictFilterAll => '全部';

  @override
  String dictFilterCustom(int count) {
    return '自定义 $count';
  }

  @override
  String get dictUntranslated => '未翻译';

  @override
  String get dictNewTagAction => '新建标签';

  @override
  String get dictFetchSourceName => 'Danbooru';

  @override
  String get dictOrderAlpha => '按字母 A–Z';

  @override
  String get dictOrderUsage => '按用量';

  @override
  String get dictDatasetOnly => '仅本数据集内';

  @override
  String get dictOrderRelevance => '按匹配度';

  @override
  String dictResultCount(int count) {
    return '$count 条结果';
  }

  @override
  String get dictCustomEmpty => '还没有自定义标签。用「新建标签」加入内置库里没有的角色或私有标签。';

  @override
  String get dictUntranslatedEmpty => '没有待翻译的标签。';

  @override
  String get dictCollectAction => '收录';

  @override
  String dictCollectedCount(int count) {
    return '已收录 $count 个标签';
  }

  @override
  String dictMissingTitle(int count) {
    return '$count 个标签不在词典中';
  }

  @override
  String get dictMissingDesc => '它们只显示原文；收录后可以补译文，也会进入自动补全';

  @override
  String get dictMissingIgnore => '忽略';

  @override
  String get dictMissingCollectAll => '全部收录为自定义';

  @override
  String dictMissingUsage(int count) {
    return '$count 张';
  }

  @override
  String dictMissingMore(int count) {
    return '还有 $count 个';
  }

  @override
  String get dictAliasesLabel => '别名';

  @override
  String get dictAliasesHint => '搜索这些写法也能命中本条';

  @override
  String get dictAiTranslateAction => '用 AI 翻译';

  @override
  String get dictAiTranslating => '翻译中…';

  @override
  String dictAiTranslateFailed(String error) {
    return 'AI 翻译失败：$error';
  }

  @override
  String get dictRevertAction => '还原';

  @override
  String dictSourceBecomes(String source) {
    return '保存后转为「$source」';
  }

  @override
  String get dictUsageLabel => '在数据集中的用量';

  @override
  String dictUsageValue(int count, int percent) {
    return '$count 张图 · 占 $percent%';
  }

  @override
  String get dictUnknownTagHint => '词典里没有这个标签';

  @override
  String get dictNewTagTitle => '新建自定义标签';

  @override
  String get dictNewTagDesc => '用于内置库里没有的角色、画风或私有标签';

  @override
  String get dictNewTagSpellingHint => 'Danbooru 拼法：小写、下划线连接';

  @override
  String dictNewTagSpellingPreview(String name) {
    return '将存为 $name';
  }

  @override
  String get dictNewTagAliasesLabel => '别名（可选，用逗号分隔）';

  @override
  String get dictNewTagAliasesHint => 'prettysammy, sammy';

  @override
  String get dictNewTagAutocompleteTitle => '加入自动补全';

  @override
  String get dictNewTagAutocompleteDesc => '在标签输入框里和内置标签一起提示';

  @override
  String get dictNewTagExistsHint => '词典里已有同名标签时不会重复添加';

  @override
  String get dictNewTagSubmit => '添加';

  @override
  String get dictFetchAction => '从 Danbooru 获取';

  @override
  String get dictFetching => '获取中…';

  @override
  String get dictFetchPromptLabel => '标签名或 Danbooru 地址';

  @override
  String get dictFetchPromptHint => 'long_hair，或从 Danbooru 复制的链接';

  @override
  String get dictFetchPromptNote =>
      'wiki 页面、投稿搜索、标签列表的地址都可以。只读取 Danbooru 的公开 API，不会向任何地方发送数据。';

  @override
  String dictFetchFailed(String error) {
    return '查询失败：$error';
  }

  @override
  String dictFetchUnknown(String tag) {
    return 'Danbooru 上没有名为「$tag」的标签';
  }

  @override
  String dictFetchedHeader(String category, int count) {
    return 'Danbooru：$category · $count 张投稿';
  }

  @override
  String get dictFetchOtherNames => 'Danbooru 上的其他名称';

  @override
  String get dictFetchUseAsTranslation => '用作译文';

  @override
  String get dictFetchWikiLabel => 'wiki 摘要';

  @override
  String get dictFetchUseAsNote => '用作注释';

  @override
  String get dictFetchNoWiki => '该标签没有 wiki 页面。';

  @override
  String get dictFetchAddAction => '加入词典';

  @override
  String get dictFetchPrivacyNote => '只读取公开 API，不上传任何数据';

  @override
  String get dictFetchLookupAction => '查询';

  @override
  String get dictFetchWillWrite => '将写入';

  @override
  String get dictFetchFieldPostCount => '投稿数';

  @override
  String get dictFetchKeepsEdits => '· 你已填写的译文与注释不会被覆盖';

  @override
  String get dictFetchAlreadyKnown => '词典里已经有这个标签了。';

  @override
  String get dictFetchWriteAction => '写入词典';

  @override
  String get dictFetchOpenAction => '查看该标签';

  @override
  String dictFetchAdded(String tag) {
    return '已加入词典：$tag';
  }

  @override
  String get dictDanbooruUpdateAction => '从 Danbooru 更新';

  @override
  String dictDanbooruUpdateDone(String tag) {
    return '已从 Danbooru 更新 $tag';
  }

  @override
  String dictDanbooruMarkedMissing(String tag) {
    return 'Danbooru 未收录“$tag”——已标记，批量补全时会跳过';
  }

  @override
  String get dictBatchAction => 'Danbooru 批量补全';

  @override
  String get dictBatchTitle => '从 Danbooru 批量补全';

  @override
  String get dictBatchDesc =>
      '为列表中还没问过 Danbooru 的标签逐个抓取别名与 wiki 摘要：别名并入词条的别名，wiki 摘要写入空白的注释——已有内容不会被覆盖。';

  @override
  String get dictBatchScopeNote => '对象是左侧列表当前显示的标签。';

  @override
  String dictBatchPending(int count) {
    return '待抓取 $count 个标签';
  }

  @override
  String dictBatchCached(int count) {
    return '已有 Danbooru 资料 $count 个';
  }

  @override
  String dictBatchMissing(int count) {
    return '已标记未收录 $count 个——将跳过';
  }

  @override
  String get dictBatchNothing => '列表中的标签都已有 Danbooru 资料。';

  @override
  String get dictBatchRateNote => '逐个抓取并在请求间稍作停顿，标签多时需要一些时间。';

  @override
  String get dictBatchStart => '开始补全';

  @override
  String get dictBatchStop => '停止';

  @override
  String dictBatchRunning(int done, int total, String tag) {
    return '正在更新 $done/$total：$tag';
  }

  @override
  String dictBatchSummary(int updated, int missing, int failed) {
    return '完成：更新 $updated 个，未收录 $missing 个，失败 $failed 个';
  }

  @override
  String dictBatchStopped(String error) {
    return '已中止：$error';
  }

  @override
  String get dataSection => '数据';

  @override
  String get dataExportTitle => '导出数据';

  @override
  String get dataExportDesc => '把 AI 后端配置、标签库和预置提示词存成一个文件';

  @override
  String get dataExportAction => '导出…';

  @override
  String get dataImportTitle => '导入数据';

  @override
  String get dataImportDesc =>
      '从导出文件恢复。跨来源覆盖服务地址时，若文件没有匹配的密钥，旧密钥会被清除。请重新输入新地址对应的密钥。';

  @override
  String get dataImportAction => '导入…';

  @override
  String get dataExportDialogTitle => '导出数据';

  @override
  String get dataExportPick => '选择要写入文件的内容。';

  @override
  String get dataExportExcludes => '不含内置词表和下载的 danbooru 全量词典——这两样随时可以重新获取。';

  @override
  String get dataExportApiKeys => '包含 API 密钥';

  @override
  String get dataExportApiKeysHint => '密钥会以明文写入文件，请妥善保管。';

  @override
  String get dataExportConfirm => '导出';

  @override
  String get dataSectionLlm => 'AI 后端配置';

  @override
  String dataSectionLlmSummary(int providers, int models) {
    return '$providers 个后端 · $models 个模型';
  }

  @override
  String get dataSectionTagLibrary => '自定义标签库';

  @override
  String dataSectionTagLibrarySummary(
    int tags,
    int groups,
    int custom,
    int translations,
    int records,
  ) {
    return '$tags 个标签 · $groups 个分组 · $custom 个自定义标签 · $translations 条译文 · $records 条 Danbooru 资料';
  }

  @override
  String get dataSectionPresets => '预置提示词';

  @override
  String dataSectionPresetsSummary(int count) {
    return '$count 条预置';
  }

  @override
  String get dataSectionMissing => '文件中没有';

  @override
  String get dataImportDialogTitle => '导入数据';

  @override
  String dataImportSource(String version, String date) {
    return '由 $version 版于 $date 导出';
  }

  @override
  String get dataImportNoKeys => '此文件不含 API 密钥。仅保留同源地址的本地密钥。';

  @override
  String get dataImportMode => '遇到已存在的内容时';

  @override
  String get dataImportModeMerge => '保留本机已有';

  @override
  String get dataImportModeOverwrite => '以文件为准';

  @override
  String get dataImportModeHint =>
      '同名服务的协议、主机或端口不同时，仅使用与所选地址匹配的密钥。覆盖后可能需要重新输入密钥。';

  @override
  String get dataImportConfirm => '导入';

  @override
  String get dataImportDoneTitle => '导入完成';

  @override
  String get dataImportNothingChanged => '文件里的内容本机都已存在。';

  @override
  String dataImportReportLlm(int added, int updated, int models) {
    return 'AI 后端配置：新增 $added 个，更新 $updated 个，新增 $models 个模型';
  }

  @override
  String dataImportReportLibrary(
    int tags,
    int groups,
    int custom,
    int translations,
    int records,
  ) {
    return '标签库：$tags 个标签，$groups 个分组，$custom 个自定义标签，$translations 条译文，$records 条 Danbooru 资料';
  }

  @override
  String dataImportReportPresets(int added, int updated) {
    return '预置提示词：新增 $added 条，更新 $updated 条';
  }

  @override
  String get dataExportPartial => '部分导出';

  @override
  String get dataExportSkippedGlossaries => '已跳过的翻译词库';

  @override
  String get dataExportBadGlossary => '格式无效或版本不受支持';

  @override
  String get dataExportUnreadableGlossary => '无法读取文件';

  @override
  String get dataExportGlossaryScanFailed => '无法列出翻译词库文件';

  @override
  String get historyOutsideScope => '本次操作涉及当前文件夹之外的文件。请切换到全部文件夹后重试。';

  @override
  String get imageProcessingHistoryWarning => '替换原文件及撤销替换都会清空字幕撤销和重做历史。';

  @override
  String get imageProcessingDerivedUndo => '删除独立数据集中的生成文件，保留原文件和字幕历史。';

  @override
  String get imageProcessingSidecarWarning =>
      '所有同名非图像文件（包括 CSV 和日志文件）都会随图像处理。匹配文件主名时忽略大小写。';

  @override
  String get imageProcessingTitle => '图像预处理';

  @override
  String get imageProcessingReview => '生成并预览';

  @override
  String get imageProcessingImages => '张图像';

  @override
  String get imageProcessingCaptions => '个附属文件';

  @override
  String get imageProcessingReplaceWarning =>
      '替换原文件。可恢复备份将保存在 .dataset-toolkit。';

  @override
  String get imageProcessingCopyWarning => '创建独立数据集，原文件保持不变。';

  @override
  String get imageProcessingCaptionWarning =>
      '描述文件原样复制。裁剪或去背景后请检查描述是否准确。此对话框的 JPEG 和补边使用白色。';

  @override
  String get imageProcessingForegroundWarning =>
      '根据前景蒙版边界裁剪，不支持指定物体检测。预览最多显示四个样本；训练前请检查全部输出。';

  @override
  String get imageProcessingBefore => '处理前';

  @override
  String get imageProcessingAfter => '处理后';

  @override
  String get imageProcessingApprove => '批准此方案';

  @override
  String get imageProcessingScope => '处理当前文件夹范围（最多 200 张）。较大数据集请缩小文件夹范围。';

  @override
  String get imageProcessingResize => '调整尺寸';

  @override
  String get imageProcessingWidth => '宽度';

  @override
  String get imageProcessingHeight => '高度';

  @override
  String get imageProcessingFit => '保持比例缩放';

  @override
  String get imageProcessingCenterCrop => '填满尺寸并居中裁剪';

  @override
  String get imageProcessingPad => '缩放并补白边';

  @override
  String get imageProcessingPrefix => '按前缀_00001 等编号重命名（可选）';

  @override
  String get imageProcessingCrop => '裁剪 x, y, 宽, 高（可选）';

  @override
  String get imageProcessingUpscale => '允许放大';

  @override
  String get imageProcessingLoadModels => '加载 AI 前景模型';

  @override
  String get imageProcessingRemoveBackground => '移除背景';

  @override
  String get imageProcessingCropForeground => '围绕前景裁剪';

  @override
  String get imageProcessingReplace => '替换原文件，而非创建独立数据集';

  @override
  String get imageProcessingOperationId => '操作 ID（重启后也可恢复）';

  @override
  String get imageProcessingUndo => '撤销 / 恢复此操作';

  @override
  String get imageProcessingOriginal => '保留原始字节（仅重命名 / 复制）';

  @override
  String get imageProcessingSaved => '查找已保存操作';

  @override
  String get llmProtocol => '协议';

  @override
  String get llmEffort => '推理强度';

  @override
  String get llmEffortDefault => '跟随端点默认';

  @override
  String get llmEffortOff => '关闭';

  @override
  String get llmReasoningDialect => '推理参数类型';

  @override
  String get llmReasoningDisabled => '不发送推理参数';
}
