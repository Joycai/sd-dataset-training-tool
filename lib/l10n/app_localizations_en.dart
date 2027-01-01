// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'DataSet Training Tool';

  @override
  String get datasetLocation => 'Dataset Location';

  @override
  String get editor => 'Editor';

  @override
  String get settings => 'Settings';

  @override
  String get toggleTheme => 'Toggle Theme';

  @override
  String get editorView => 'Editor View';

  @override
  String get settingsView => 'Settings View';

  @override
  String get language => 'Language';

  @override
  String get captionTypesTitle => 'Caption Types';

  @override
  String get captionTypesDesc =>
      'Keep several caption files per image; enabled types appear in the navigator\'s and the editor\'s switcher';

  @override
  String get captionTypeName => 'Name';

  @override
  String get captionTypeNameHint => 'Untitled type';

  @override
  String get captionTypeFormat => 'Format';

  @override
  String get captionTypeExtension => 'Extension';

  @override
  String get captionTypeAdd => 'Add type';

  @override
  String get captionTypeEnabled => 'Enabled';

  @override
  String get captionTypeDefaultBadge => 'Default';

  @override
  String get captionTypeDefaultHint => 'The default type is always enabled';

  @override
  String get captionTypeRules =>
      'Extensions must be unique · the default type cannot be disabled or deleted';

  @override
  String get captionTypeFormatTooltip =>
      'Format: how this type\'s caption files are parsed — comma-separated tags, tags plus a trailing sentence, a JSON document, or natural-language sentences';

  @override
  String get captionTypeFormatTags => 'WD14 tags';

  @override
  String get captionTypeFormatTagsDesc =>
      'Comma-separated · editable tag chips';

  @override
  String get captionTypeFormatAnimaTag => 'Anima Tag';

  @override
  String get captionTypeFormatAnimaTagDesc =>
      'Tags, then a period, then a sentence';

  @override
  String get captionTypeFormatJson => 'Anima JSON';

  @override
  String get captionTypeFormatJsonDesc =>
      'Structured document · read-only tag view';

  @override
  String get captionTypeFormatNl => 'Natural language';

  @override
  String get captionTypeFormatNlDesc => 'Full text · split into sentences';

  @override
  String get captionTypeDuplicate =>
      'This extension is already used by another caption type';

  @override
  String get captionTypeInvalid => 'Not a usable caption extension';

  @override
  String get captionTypePickerTooltip =>
      'Switch caption type. The editor, batch edits and the AI assistant all read and write this type\'s caption files.';

  @override
  String get resetSettings => 'Reset Settings';

  @override
  String get resetSettingsConfirmationTitle => 'Confirm Reset';

  @override
  String get resetSettingsConfirmationContent =>
      'Reset settings and clear the tag library? Pending caption edits will be saved and the current dataset closed. This cannot be undone.';

  @override
  String get cancel => 'Cancel';

  @override
  String get done => 'Done';

  @override
  String get confirm => 'Confirm';

  @override
  String get save => 'Save';

  @override
  String get commonTags => 'Common Tags';

  @override
  String get import => 'Import/Replace';

  @override
  String get newTags => 'New Tags (Click to add)';

  @override
  String get importTagsTitle => 'Import/Replace Common Tags';

  @override
  String get importTagsContent =>
      'Paste comma-separated tags here. This will replace all existing common tags.';

  @override
  String get add => 'Add';

  @override
  String get delete => 'Delete';

  @override
  String get addTagsTitle => 'Add Common Tags';

  @override
  String get addTagsContent =>
      'Paste comma-separated tags to add to the existing list.';

  @override
  String get imageTags => 'Image Tags';

  @override
  String get searchFilenameHint => 'Search filenames';

  @override
  String get subdirAll => 'All folders';

  @override
  String get subdirRoot => 'Root folder';

  @override
  String get subdirPickerTooltip =>
      'Switch subdirectory. The selected folder also scopes the tag statistics, the batch edits and the AI assistant.';

  @override
  String subdirScopeNotice(String name) {
    return 'Scope: $name';
  }

  @override
  String get subdirScopeClearTooltip => 'Back to the whole dataset';

  @override
  String get filterAll => 'All';

  @override
  String get filterUntagged => 'Untagged';

  @override
  String get filterTagged => 'Tagged';

  @override
  String columnsCount(int count) {
    return '$count col';
  }

  @override
  String get openFolder => 'Open Folder';

  @override
  String get refresh => 'Refresh';

  @override
  String get thumbFitTooltip => 'Fit thumbnails: show the whole image';

  @override
  String get thumbFillTooltip => 'Fill thumbnails: crop to fill the cell';

  @override
  String get noImagesFound => 'No images yet. Open a folder to start.';

  @override
  String get noMatches => 'No images match the current filter.';

  @override
  String scanError(String error) {
    return 'Failed to scan directory: $error';
  }

  @override
  String get noDatasetOpen => 'No folder open';

  @override
  String imageCountShort(int count) {
    return '$count images';
  }

  @override
  String tagCountShort(int count) {
    return '$count tags';
  }

  @override
  String get selectImageHint => 'Select an image from the assets panel.';

  @override
  String get previousImage => 'Previous image';

  @override
  String get nextImage => 'Next image';

  @override
  String get fitToWindow => 'Fit to window';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get zoomOut => 'Zoom out';

  @override
  String get openInNewWindow => 'Open in separate window';

  @override
  String get textTab => 'Text';

  @override
  String get tagsTab => 'Tags';

  @override
  String get jsonTab => 'JSON';

  @override
  String get sentencesTab => 'Sentences';

  @override
  String get captionJsonEmpty => 'No caption yet.';

  @override
  String captionJsonInvalid(String error) {
    return 'Invalid JSON — $error';
  }

  @override
  String tagCount(int count) {
    return '$count tags';
  }

  @override
  String savedAt(String time) {
    return 'Saved $time';
  }

  @override
  String get unsavedChanges => 'Unsaved changes';

  @override
  String get savingNow => 'Saving';

  @override
  String get batchUnverifiedEmpty =>
      'The server returned no verified tag predictions. The existing caption was kept.';

  @override
  String get captionReadFailed =>
      'Cannot read this caption. Editing is disabled until it can be reloaded.';

  @override
  String get batchSharedCaption =>
      'Multiple images share this caption. Automatic writing was skipped.';

  @override
  String get undoConflictHint =>
      'Some captions have changed. Those files were not overwritten.';

  @override
  String get saveFailed => 'Save failed';

  @override
  String get captionHint => 'Write the caption here, tags separated by commas';

  @override
  String get captionHintProse =>
      'Write the description here, in plain sentences';

  @override
  String get addTagHint => 'Type a tag and press Enter';

  @override
  String get noTagsYet => 'No tags yet.';

  @override
  String get editTagTitle => 'Edit Tag';

  @override
  String get addSentenceHint => 'Type a sentence and press Enter';

  @override
  String get noSentencesYet => 'No description yet.';

  @override
  String get editSentenceTitle => 'Edit Sentence';

  @override
  String sentenceCount(int count) {
    return '$count sentences';
  }

  @override
  String get captionDescriptionLabel => 'Description';

  @override
  String get captionDescriptionHint =>
      'A sentence or two about the image, appended after the tags';

  @override
  String get captionDescriptionTooltip =>
      'The Anima Tag natural-language part: it is written after the last tag and a period, is never split into tags, and always stays last.';

  @override
  String get tagSortModeTooltip => 'Sort mode: drag tags to reorder';

  @override
  String get tagAnchorHolderTooltip =>
      'Set insert anchor: new tags are added after this tag ([ / ] to move, click again to clear)';

  @override
  String anchorStatusLabel(String tag) {
    return 'Insert anchor: $tag';
  }

  @override
  String get anchorClearTooltip =>
      'New tags are inserted after this tag; click to clear (back to append at end)';

  @override
  String get aiInterrogateButton => 'AI tag';

  @override
  String get aiInterrogating => 'Tagging…';

  @override
  String get aiDescribeButton => 'AI describe';

  @override
  String get aiDescribing => 'Describing…';

  @override
  String get aiParamsTitle => 'AI tagging parameters';

  @override
  String get aiServerUrl => 'Server URL';

  @override
  String get aiModelLabel => 'Model';

  @override
  String get aiNoModels => 'No models yet — refresh to fetch';

  @override
  String get aiRefreshModels => 'Refresh model list';

  @override
  String get aiModelGroupTag => 'Tag models · booru style';

  @override
  String get aiModelGroupCaption => 'Natural language captions';

  @override
  String aiModelLegacyGroup(Object count) {
    return 'Legacy models ($count)';
  }

  @override
  String get aiModelFilterHint => 'Filter models…';

  @override
  String get aiModelFilterNoMatch => 'No matching models';

  @override
  String get aiBadgeRecommended => 'Recommended';

  @override
  String get aiBadgeUncensored => 'Uncensored';

  @override
  String get aiVramFootnote =>
      'VRAM figures are estimates; amber means demanding.';

  @override
  String get aiThresholdCaptionNote =>
      'The selected model outputs captions; the threshold has no effect.';

  @override
  String get aiThresholdLabel => 'Threshold';

  @override
  String get aiUseModelDefault => 'Model default';

  @override
  String get aiThresholdDesc => 'Lower values produce more tags.';

  @override
  String get aiIgnoreTagsLabel => 'Ignored tags';

  @override
  String get aiIgnoreTagsDesc =>
      'Comma-separated. These tags never appear in AI results.';

  @override
  String get aiUnderscoreToSpaces => 'Underscores to spaces';

  @override
  String get aiEscapeParentheses => 'Escape parentheses \\( \\)';

  @override
  String get aiConnecting => 'Connecting';

  @override
  String get aiConnectionOk => 'Connected';

  @override
  String get aiConnectionFail => 'Unreachable';

  @override
  String get aiConnectionUnknown => 'Unknown';

  @override
  String get aiCurrentTagsHeader => 'Current tags';

  @override
  String get aiResultHeader => 'AI results';

  @override
  String aiMissingCount(int count) {
    return '$count not in AI results';
  }

  @override
  String aiNewCount(int count) {
    return '$count new';
  }

  @override
  String get aiShowNewOnly => 'New only';

  @override
  String get aiLegendNew => 'New (click to add)';

  @override
  String get aiLegendMissing => 'Not in AI results';

  @override
  String get aiLegendMatched => 'Matched';

  @override
  String aiAddAllNew(int count) {
    return 'Add all new ($count)';
  }

  @override
  String get aiRerun => 'Re-run';

  @override
  String get aiExitCompare => 'Exit compare';

  @override
  String compareModeCapsule(int count) {
    return 'Compare mode · $count with results';
  }

  @override
  String get compareModeHint => 'Accept or reject AI results one by one';

  @override
  String get compareModeExitGlobal => 'Exit compare mode';

  @override
  String compareBadgePending(int count) {
    return '$count to review';
  }

  @override
  String get compareBadgeReviewed => 'Reviewed';

  @override
  String get aiExitCompareTooltip =>
      'Exit compare mode (applies to all images)';

  @override
  String get aiNoResultYet => 'No result for this image yet.';

  @override
  String get aiFirstRunHint =>
      'First use of a model downloads it — this can take a while.';

  @override
  String get aiNoModelSelected => 'No model selected. Check the AI parameters.';

  @override
  String get aiCaptionModelRequired =>
      'The selected model outputs tags, not sentences. Pick a natural-language caption model.';

  @override
  String get aiTagModelRequired =>
      'The selected model writes sentences, not tags. Pick a tagger model.';

  @override
  String get aiDescribeEmpty => 'The model returned no description.';

  @override
  String aiFailed(String error) {
    return 'AI tagging failed: $error';
  }

  @override
  String get batchTagButton => 'Batch tagging';

  @override
  String get batchTagTitle => 'Batch AI tagging';

  @override
  String get batchTagParamsHint =>
      'Threshold, ignored tags and normalization follow the AI parameters.';

  @override
  String get batchTagOpenParams => 'AI parameters…';

  @override
  String get batchTagModeLabel => 'Mode';

  @override
  String get batchTagModeAppend => 'Append';

  @override
  String get batchTagModeOverwrite => 'Overwrite';

  @override
  String get batchTagModeRecognize => 'Recognize';

  @override
  String get batchTagModeRecognizeDesc =>
      'Interrogates and caches results without touching caption files; when finished, compare mode opens for per-image review.';

  @override
  String get batchTagModeAppendDesc =>
      'New AI tags are appended after each image\'s existing tags; duplicates are never added.';

  @override
  String get batchTagModeOverwriteDesc =>
      'AI results replace each image\'s existing tags; configure below which existing tags survive.';

  @override
  String get batchTagProseTitle => 'Batch AI description';

  @override
  String get batchTagProseNote =>
      'The active caption type is prose, so this runs a natural-language caption model over every image.';

  @override
  String get batchTagModeAppendProseDesc =>
      'The description is appended to each image\'s existing sentences; sentences already there are not repeated.';

  @override
  String get batchTagModeOverwriteProseDesc =>
      'The description replaces each image\'s caption entirely.';

  @override
  String get batchTagJsonUnsupported =>
      'The active caption type is JSON. Batch tagging would flatten each document into a comma-separated line, so it is not available here — use the assistant\'s JSON caption tools instead.';

  @override
  String get batchTagPreservedLabel => 'Preserved tags';

  @override
  String get batchTagPreservedDesc =>
      'Comma-separated. These existing tags survive the overwrite.';

  @override
  String get batchTagKeepFirstN => 'Keep first N existing tags';

  @override
  String get batchTagBlacklistLabel => 'Blacklist';

  @override
  String get batchTagBlacklistDesc =>
      'Comma-separated. These tags are never appended.';

  @override
  String batchTagScopeFiltered(Object count) {
    return 'Only the $count filtered images';
  }

  @override
  String batchTagTargetCount(Object count) {
    return '$count images will be processed, one at a time.';
  }

  @override
  String get batchTagStart => 'Start';

  @override
  String batchTagRunning(Object completed, Object total) {
    return 'Batch tagging $completed/$total';
  }

  @override
  String batchTagProgressCounts(Object changed, Object failed) {
    return 'Changed $changed · Failed $failed';
  }

  @override
  String get batchTagHide => 'Run in background';

  @override
  String get batchTagCancel => 'Cancel run';

  @override
  String get batchTagCancelling => 'Cancelling…';

  @override
  String get batchTagInvalidated => 'Batch interrupted by a dataset rescan';

  @override
  String get batchTagCancelled => 'Batch cancelled';

  @override
  String get batchTagDoneTitle => 'Batch tagging finished';

  @override
  String get batchTagProseDoneTitle => 'Batch AI description finished';

  @override
  String batchTagDoneSummary(Object completed, Object changed, Object failed) {
    return '$completed images processed: $changed changed, $failed failed.';
  }

  @override
  String batchTagRecognizeDoneSummary(
    Object completed,
    Object changed,
    Object failed,
  ) {
    return '$completed images processed: $changed recognized, $failed failed.';
  }

  @override
  String get batchTagRecognizeDoneHint =>
      'Compare mode is on: switch images to review the AI suggestions.';

  @override
  String get batchTagUndoHint => 'Use undo in the top bar to revert this run.';

  @override
  String get batchTagOperationLabel => 'batch AI tagging';

  @override
  String get batchTagProseOperationLabel => 'batch AI description';

  @override
  String get rightTabLibrary => 'Library';

  @override
  String get rightTabDataset => 'Dataset';

  @override
  String get datasetTagsTitle => 'Dataset Tags';

  @override
  String get datasetTagsEmpty => 'No tags in this dataset yet.';

  @override
  String get datasetTagsHint =>
      '✓ = on the current image. Right-click for actions';

  @override
  String get clearTagFilter => 'Clear tag filter';

  @override
  String get menuFilterInclude => 'Only images with this tag';

  @override
  String get menuFilterExclude => 'Only images without this tag';

  @override
  String get menuReplaceAppend => 'Replace / append…';

  @override
  String get menuDeleteGlobal => 'Delete from all images';

  @override
  String get tagMenuOpenDictionary => 'Open in dictionary…';

  @override
  String get tagMenuRemoveFromImage => 'Remove from this image';

  @override
  String get tagMenuSetAnchor => 'Set as insertion anchor';

  @override
  String get tagMenuClearAnchor => 'Clear insertion anchor';

  @override
  String get tagMenuAddToLibrary => 'Add to library';

  @override
  String get tagMenuApplySuggestion => 'Apply suggestion';

  @override
  String get deleteTagConfirmTitle => 'Delete tag everywhere';

  @override
  String deleteTagConfirmContent(int count, String tag) {
    return 'Remove \"$tag\" from $count images? This can be undone from the toolbar.';
  }

  @override
  String deleteTagConfirmButton(int count) {
    return 'Delete ($count)';
  }

  @override
  String get datasetTagSortAlphaTooltip => 'Sort tags alphabetically';

  @override
  String get datasetReorderMenuLabel => 'Sort all images\' tags…';

  @override
  String get datasetReorderDialogTitle => 'Sort tags everywhere';

  @override
  String datasetReorderDialogContent(int count) {
    return 'Reorders every image\'s tags to match the order shown in this list. Applies to $count images.';
  }

  @override
  String get addTagsGlobalTooltip => 'Add tags to all images…';

  @override
  String get addTagsGlobalTitle => 'Add tags to all images';

  @override
  String get addTagsPositionLabel => 'Insert position';

  @override
  String get addTagsPosHead => 'Start';

  @override
  String get addTagsPosTail => 'End';

  @override
  String get addTagsPosIndex => 'At position';

  @override
  String get addTagsIndexHint => '1 = first';

  @override
  String addTagsGlobalTargetCount(int count) {
    return 'Tags will be added to $count images; tags an image already has are skipped.';
  }

  @override
  String opAddGlobalLabel(String tags) {
    return 'add \"$tags\"';
  }

  @override
  String get replaceDialogTitle => 'Replace / append';

  @override
  String get replaceModeReplace => 'Replace with';

  @override
  String get replaceModeBefore => 'Insert before';

  @override
  String get replaceModeAfter => 'Insert after';

  @override
  String get replaceInputHint => 'Comma-separated tags';

  @override
  String replaceAffectedCount(int count) {
    return 'Applies to $count images';
  }

  @override
  String applyCountButton(int count) {
    return 'Apply ($count)';
  }

  @override
  String get apply => 'Apply';

  @override
  String filesUpdated(int count) {
    return '$count files updated';
  }

  @override
  String get noFilesChanged => 'No files needed changes.';

  @override
  String undoFailedRetryHint(int count) {
    return '$count files could not be written — the operation is still on the stack, undo again to retry them';
  }

  @override
  String filesFailed(int count) {
    return '$count files could not be written';
  }

  @override
  String get filterPanelTitle => 'Gallery filter';

  @override
  String filterStatus(int shown, int total) {
    return 'Filtered · $shown / $total match';
  }

  @override
  String filterMatches(int shown, int total) {
    return '$shown / $total match';
  }

  @override
  String get filterOpAnd => 'AND';

  @override
  String get filterOpOr => 'OR';

  @override
  String get filterToggleOpTooltip => 'Toggle this group\'s AND/OR';

  @override
  String get filterToggleRoleTooltip => 'Toggle include/exclude';

  @override
  String get filterRemoveConditionTooltip => 'Remove condition';

  @override
  String get filterAddTooltip => 'Add condition / sub-group';

  @override
  String get filterAddCondition => 'Add condition…';

  @override
  String get filterAddSubgroup => 'Add sub-group';

  @override
  String get filterDissolveGroupTooltip => 'Dissolve group (children move up)';

  @override
  String get filterPickerTitle => 'Add filter condition';

  @override
  String get filterRoleInclude => 'Include';

  @override
  String get filterRoleExclude => 'Exclude';

  @override
  String get undo => 'Undo';

  @override
  String get redo => 'Redo';

  @override
  String undoTooltip(String action) {
    return 'Undo: $action';
  }

  @override
  String redoTooltip(String action) {
    return 'Redo: $action';
  }

  @override
  String opDeleteLabel(String tag) {
    return 'delete \"$tag\"';
  }

  @override
  String opReplaceLabel(String tag) {
    return 'replace \"$tag\"';
  }

  @override
  String opInsertLabel(String tag) {
    return 'append next to \"$tag\"';
  }

  @override
  String get opReorderLabel => 'sort tags everywhere';

  @override
  String get tagLibraryTitle => 'Tag Library';

  @override
  String get filterTagsHint => 'Filter tags';

  @override
  String get clickToApplyHint => 'Click to apply, click again to remove';

  @override
  String get newTagsSection => 'New in this image';

  @override
  String get addAllToLibrary => 'Add all';

  @override
  String get legendApplied => 'Applied';

  @override
  String get legendNotApplied => 'Not applied';

  @override
  String get legendNew => 'New';

  @override
  String get removeFromLibrary => 'Remove from library';

  @override
  String get libraryEmpty =>
      'The library is empty. Use the plus button to add tags.';

  @override
  String get libraryNoMatches => 'No tag matches the filter.';

  @override
  String get libraryStatusAll => 'All';

  @override
  String get libraryStatusUsed => 'Used';

  @override
  String get libraryStatusUnused => 'Unused';

  @override
  String get libraryStatusNew => 'New';

  @override
  String libraryGroupUsage(int used, int total) {
    return '$used/$total used';
  }

  @override
  String get libraryDatasetOnly => 'Current dataset only';

  @override
  String libraryDatasetOnlyHidden(int count) {
    return '$count library tags hidden';
  }

  @override
  String libraryMoreTags(int count) {
    return '+$count more';
  }

  @override
  String get libraryShowLess => 'Show less';

  @override
  String get libraryCollapseAllTooltip => 'Collapse all groups';

  @override
  String get libraryExpandAllTooltip => 'Expand all groups';

  @override
  String get libraryBrowseHint =>
      'Click a header to fold a group · rows are capped at two';

  @override
  String get libraryUngroupedPending => 'needs filing';

  @override
  String get moreActionsTooltip => 'More actions';

  @override
  String get importFromFile => 'Import from file…';

  @override
  String get exportLibraryMenu => 'Export tags (with groups)…';

  @override
  String get exportGroupsMenu => 'Export groups only…';

  @override
  String get clearLibrary => 'Clear library';

  @override
  String clearLibraryConfirmContent(int count) {
    return 'Remove all $count tags? Groups are kept.';
  }

  @override
  String importSummary(int tags, int groups) {
    return 'Imported $tags tags, created $groups groups';
  }

  @override
  String importFailedMsg(String error) {
    return 'Import failed: $error';
  }

  @override
  String exportedTo(String path) {
    return 'Exported: $path';
  }

  @override
  String exportFailedMsg(String error) {
    return 'Export failed: $error';
  }

  @override
  String get newGroupTitle => 'New group';

  @override
  String get editGroupTitle => 'Edit group';

  @override
  String get groupNameHint => 'Group name';

  @override
  String get groupColorLabel => 'Color';

  @override
  String get customColorLabel => 'Custom';

  @override
  String get ungroupedSection => 'Ungrouped';

  @override
  String get groupEditModeTooltip => 'Organize mode';

  @override
  String get organizeModeTitle => 'Organize mode';

  @override
  String get organizeModeDone => 'Done';

  @override
  String organizeSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tags selected',
      one: '1 tag selected',
      zero: 'Nothing selected',
    );
    return '$_temp0';
  }

  @override
  String get organizeHint =>
      'Shift-click for a range · drag a selection onto any header to move it';

  @override
  String get organizeMoveToGroup => 'Move to group';

  @override
  String get organizeMergeInto => 'Merge into…';

  @override
  String get organizeDelete => 'Delete';

  @override
  String get organizeDropHere => 'Drag here, or use \"Move to group\"';

  @override
  String organizeDeleteConfirm(int count) {
    return 'Remove $count tags from the library?';
  }

  @override
  String get mergeTagsTitle => 'Merge into one tag';

  @override
  String mergeTagsSources(int count) {
    return 'Merging $count tags';
  }

  @override
  String get mergeTagsTargetLabel => 'Merged tag';

  @override
  String get mergeTagsRewriteCaptions => 'Rewrite dataset captions too';

  @override
  String get mergeTagsRewriteHint =>
      'Replaces them in every caption of the current scope. Undoable.';

  @override
  String mergeTagsSummary(String tag, int files) {
    return 'Merged into \"$tag\" · $files captions rewritten';
  }

  @override
  String opMergeLabel(String tag) {
    return 'merge into \"$tag\"';
  }

  @override
  String get aiGroupButton => 'AI grouping';

  @override
  String get aiGroupTitle => 'AI grouping';

  @override
  String aiGroupRunning(int done, int total) {
    return 'Asking the model… $done/$total';
  }

  @override
  String aiGroupIntro(int count) {
    return '$count suggestions. Confirm them one at a time, or accept all.';
  }

  @override
  String aiGroupAcceptAll(int count) {
    return 'Accept all ($count)';
  }

  @override
  String get aiGroupIgnoreAll => 'Ignore all';

  @override
  String get aiGroupNewGroupBadge => 'new';

  @override
  String aiGroupSkippedContext(int count) {
    return 'Skipped $count tag(s) with too little room for a reply. Shorten the glosses or use a model with a larger context window or output limit.';
  }

  @override
  String get aiGroupEmpty =>
      'The model had no usable suggestion for these tags.';

  @override
  String aiGroupNoReply(int failed, int total) {
    return 'The model returned nothing for $failed of $total batches. Its output-length limit is probably too low — raise \"max output tokens\" for this model in settings, then try again.';
  }

  @override
  String aiGroupUnreadable(int failed, int total) {
    return 'The model\'s answer could not be read for $failed of $total batches. Try again, or pick a different model.';
  }

  @override
  String get aiGroupModelLabel => 'Model';

  @override
  String get aiGroupStart => 'Start';

  @override
  String aiGroupSetupHint(int count) {
    return '$count ungrouped tags will be sent to the model. Nothing changes until you accept a suggestion.';
  }

  @override
  String get aiGroupLogTitle => 'Run log';

  @override
  String aiGroupLogModel(String name) {
    return 'Model: $name';
  }

  @override
  String aiGroupLogBatchStart(int index, int total, int size) {
    return 'Batch $index/$total · $size tags · asking…';
  }

  @override
  String aiGroupLogBatchDone(int index, int total, int count) {
    return 'Batch $index/$total · $count placements';
  }

  @override
  String get aiGroupLogBatchEmpty => 'The model returned nothing at all.';

  @override
  String get aiGroupLogBatchTruncated =>
      'The answer was cut off by the output-length limit.';

  @override
  String get aiGroupLogBatchUnreadable => 'The answer could not be read.';

  @override
  String aiGroupLogDone(int count) {
    return 'Done · $count suggestions';
  }

  @override
  String get aiGroupRetry => 'Try again';

  @override
  String aiGroupFailed(String error) {
    return 'AI grouping failed: $error';
  }

  @override
  String get aiGroupNoBackend => 'Configure an AI backend in settings first.';

  @override
  String aiGroupApplied(int count) {
    return 'Filed $count tags';
  }

  @override
  String get changeGroupColorTooltip => 'Change group color';

  @override
  String get moveGroupUpTooltip => 'Move group up';

  @override
  String get moveGroupDownTooltip => 'Move group down';

  @override
  String sendToGroup(String name) {
    return 'Send to $name';
  }

  @override
  String get sendToNewGroup => 'New group and send…';

  @override
  String get removeFromGroup => 'Remove from group';

  @override
  String get groupEditSelectAction => 'Select';

  @override
  String get groupEditDeselectAction => 'Deselect';

  @override
  String get groupEditSelectAllInGroupAction => 'Select all in group';

  @override
  String get editGroupMenu => 'Edit group…';

  @override
  String get deleteGroupMenu => 'Delete group';

  @override
  String deleteGroupConfirmContent(String name) {
    return 'Delete group \"$name\"? Its tags return to Ungrouped.';
  }

  @override
  String taggedProgress(int tagged, int total) {
    return 'Tagged $tagged / $total';
  }

  @override
  String get autoSaveOnStatus => 'Auto-save on';

  @override
  String get autoSaveOffStatus => 'Auto-save off';

  @override
  String shortcutHints(String mod) {
    return '$mod+S save · $mod+E AI tag · $mod+Z undo';
  }

  @override
  String get aiServiceConnected => 'AI service connected';

  @override
  String get aiServiceOffline => 'AI service offline';

  @override
  String get navBrowse => 'Browse';

  @override
  String get toggleNavigator => 'Show / hide navigator';

  @override
  String get toggleInspector => 'Show / hide inspector';

  @override
  String get appearanceSection => 'Appearance';

  @override
  String get datasetSection => 'Dataset';

  @override
  String get shortcutsSection => 'Shortcuts';

  @override
  String get shortcutsDesc => 'Global keyboard shortcuts for the workbench.';

  @override
  String get shortcutFilterLabel => 'Focus tag filter';

  @override
  String get shortcutAiTagLabel => 'AI tag current image';

  @override
  String get shortcutNavigateImagesLabel => 'Previous / next image';

  @override
  String get shortcutMoveAnchorLabel => 'Move insertion anchor';

  @override
  String get dangerZone => 'Danger Zone';

  @override
  String get languageDesc => 'Interface display language';

  @override
  String get themeTitle => 'Theme';

  @override
  String get themeDesc => 'Dark is easier on the eyes for long sessions';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System';

  @override
  String get fontTitle => 'Font';

  @override
  String get fontDesc =>
      'UI font. HarmonyOS Sans and MiSans are downloaded on first use';

  @override
  String get fontSystem => 'System font';

  @override
  String get fontHarmony => 'HarmonyOS Sans';

  @override
  String get fontMiSans => 'MiSans';

  @override
  String get fontDownloadConfirmTitle => 'Download font';

  @override
  String fontDownloadConfirmContent(String font) {
    return 'Using $font for the first time requires downloading the official font package into the app data directory. This only happens once. Download now?';
  }

  @override
  String get fontDownloadAction => 'Download';

  @override
  String fontDownloadingTitle(String font) {
    return 'Downloading $font…';
  }

  @override
  String fontDownloadFailed(String error) {
    return 'Font download failed: $error';
  }

  @override
  String get includeSubdirsTitle => 'Include subdirectories';

  @override
  String get includeSubdirsDesc =>
      'Recursively scan all folders inside the opened directory';

  @override
  String get autoSaveTitle => 'Auto-save';

  @override
  String get autoSaveDesc =>
      'Write the caption file 0.8 s after you stop editing';

  @override
  String get resetDesc =>
      'Restore defaults, clear the tag library and close the current dataset.';

  @override
  String get resetAction => 'Reset';

  @override
  String get accentTitle => 'Theme Color';

  @override
  String get accentDesc =>
      'Base color; surfaces, borders and highlights across the UI are tinted from it';

  @override
  String get accentTeal => 'Teal';

  @override
  String get accentBlue => 'Blue';

  @override
  String get accentIndigo => 'Indigo';

  @override
  String get accentViolet => 'Violet';

  @override
  String get accentRose => 'Rose';

  @override
  String get accentGreen => 'Green';

  @override
  String get aboutSection => 'About';

  @override
  String get versionTitle => 'Version';

  @override
  String get versionDesc => 'Current application version';

  @override
  String get licenseTitle => 'License';

  @override
  String get sourceCodeTitle => 'Source Code';

  @override
  String get close => 'Close';

  @override
  String get agentPanelTitle => 'AI Assistant';

  @override
  String get agentMinimize => 'Collapse panel';

  @override
  String get agentExpand => 'Expand panel';

  @override
  String get agentNewSession => 'New conversation';

  @override
  String get agentStop => 'Stop';

  @override
  String get agentSend => 'Send';

  @override
  String get agentInputHint => 'Ask about or edit your dataset…';

  @override
  String get agentNoProfileHint =>
      'No LLM backend configured yet. Add one in Settings to start using the assistant.';

  @override
  String get agentOpenSettings => 'Open Settings';

  @override
  String get agentRunning => 'Thinking…';

  @override
  String agentTokensUsed(int count) {
    return '$count tokens used this conversation';
  }

  @override
  String get agentExpandInput => 'Expand input';

  @override
  String get agentKeyHint => 'Enter to send · Shift+Enter for a new line';

  @override
  String get agentComposerTitle => 'Compose message';

  @override
  String get agentQuestionTitle => 'The assistant is asking';

  @override
  String get agentQuestionCustomHint => 'Type a custom answer…';

  @override
  String get agentQuestionDismiss => 'Dismiss without answering';

  @override
  String get agentStoppedNotice => 'Stopped.';

  @override
  String get agentSessionResetNotice => 'Dataset changed — conversation reset.';

  @override
  String get agentSwitchProfile => 'Switch backend';

  @override
  String get agentRetrySettingsChangedNotice =>
      'Model settings changed or were removed. The old request was not retried. Send your request again to start a new conversation; previously completed actions remain in effect.';

  @override
  String agentProfileSwitchedNotice(String name) {
    return 'Switched to \"$name\" — the next message starts a new conversation, without the context above.';
  }

  @override
  String get agentErrorTitle => 'The request failed';

  @override
  String get agentRetry => 'Try again';

  @override
  String get agentTurnLimitTitle => 'Keep going?';

  @override
  String agentTurnLimitBody(int count) {
    return 'The assistant has run $count turns for this request — one per image when it works through a dataset one by one. Continue, or stop here?';
  }

  @override
  String get agentTurnLimitContinue => 'Continue';

  @override
  String get agentTurnLimitStop => 'Stop here';

  @override
  String get agentTurnLimitCustomHint =>
      'Continue with instructions (optional)…';

  @override
  String agentTurnLimitContinuedNotice(int count) {
    return 'Continued past $count turns.';
  }

  @override
  String get agentTurnLimitStoppedNotice =>
      'Stopped at the turn limit. Send a message to pick the task back up.';

  @override
  String get agentOutputTruncatedNotice =>
      'The reply was cut off by the output token limit. Raise the model\'s max output tokens in Settings if this keeps happening.';

  @override
  String agentContextCompactedNotice(int count) {
    return 'Folded $count earlier item(s) to fit the model\'s context window; the assistant may no longer recall their details.';
  }

  @override
  String get agentContextOverBudgetNotice =>
      'The conversation no longer fits the model\'s context window even after folding. The request was sent anyway and may fail — consider starting a new conversation.';

  @override
  String get agentReasoningLabel => 'Thinking';

  @override
  String get agentConfirmTitle => 'The assistant wants to modify captions';

  @override
  String get agentConfirmAllow => 'Allow';

  @override
  String get agentConfirmAllowAll => 'Allow all this conversation';

  @override
  String get agentConfirmReject => 'Reject';

  @override
  String get agentTokenCapTitle => 'Conversation token budget';

  @override
  String get agentTokenCapDesc =>
      'Limit total tokens used per conversation, starting with the next one. Each request may compact history and keeps at most the 4 most recent images.';

  @override
  String get agentTokenCapUnlimited => 'No limit';

  @override
  String get agentTokenCapNotice =>
      'This conversation reached its token budget. Start a new conversation, or raise the budget in Settings.';

  @override
  String agentTokensUsedOfCap(int used, int cap) {
    return '$used / $cap tokens used this conversation';
  }

  @override
  String get agentToolPacksTitle => 'Assistant tools';

  @override
  String get agentToolPacksHint =>
      'Every tool the assistant is given is re-sent on each turn. Switching off the ones you never ask for leaves more of the context window for the actual work. Changes apply to the next conversation.';

  @override
  String get agentToolPackTagLibraryTitle => 'Tag library tools';

  @override
  String get agentToolPackTagLibraryDesc =>
      'File, add, remove and recolor tag library groups. Switched off, the assistant can still read the library but not change it.';

  @override
  String get agentToolPackTranslationTitle => 'Tag translation tools';

  @override
  String get agentToolPackTranslationDesc =>
      'Fill in the tag glossary, looking proper names up on danbooru. Switched off, the assistant will say it has no such tool.';

  @override
  String get agentToolPackMergeRulesTitle => 'Character sheet rules';

  @override
  String get agentToolPackMergeRulesDesc =>
      'Propose merge rules from a character\'s reference images. Only the character sheet workflow uses this.';

  @override
  String get agentConfirmWritesTitle => 'Confirm writes';

  @override
  String get agentConfirmWritesDesc =>
      'Unless you select “Allow all this conversation”, ask before the assistant edits captions, deletes library tags or groups, or applies or undoes image operations. Caption undo excludes tag library and dictionary changes.';

  @override
  String get promptPresetsTitle => 'Prompt presets';

  @override
  String get promptPresetsDesc =>
      'Save prompts you use often and drop them into the assistant\'s input with one click';

  @override
  String get promptPresetsEmpty => 'No prompt presets yet';

  @override
  String get promptPresetsManage => 'Manage presets…';

  @override
  String get promptPresetAdd => 'Add prompt';

  @override
  String get promptPresetNewName => 'New prompt';

  @override
  String get promptPresetUntitled => 'Untitled';

  @override
  String get promptPresetName => 'Name';

  @override
  String get promptPresetContent => 'Prompt text';

  @override
  String get promptPresetContentHint =>
      'The text inserted into the assistant\'s input…';

  @override
  String get promptPresetSelectHint =>
      'Select a prompt on the left, or add a new one.';

  @override
  String get promptPresetMoveUp => 'Move up';

  @override
  String get promptPresetMoveDown => 'Move down';

  @override
  String get promptPresetDeleteConfirmTitle => 'Delete prompt';

  @override
  String promptPresetDeleteConfirmContent(String name) {
    return 'Delete \"$name\"? This cannot be undone.';
  }

  @override
  String get builtinPresetsSection => 'Built-in prompts';

  @override
  String get animaJsonGeneratePresetTitle => 'WD14 tags to Anima JSON';

  @override
  String get animaJsonGeneratePresetBody =>
      'Convert this dataset\'s WD14 tag captions into Anima JSON captions (the AnimaLoraToolkit simplified format).\n\nTarget fields, in order: quality (fixed value), count (people count), character, series, artist (fixed value), appearance (array: hair, eyes, body, clothing, accessories), tags (array: actions, expressions, composition, viewpoint and everything else — the catch-all), environment (array: indoors/outdoors, sky, lighting, scenery), nl (natural-language description, empty string for now).\n\nSteps:\n1. Confirm with get_dataset_overview that a JSON-format caption type is configured; if not, stop and tell me to add one in the caption type settings first.\n2. Get every tag with get_tag_stats and sort each one into the fields above to build the assign map; leave any tag you are unsure about out of assign so it falls into the tags catch-all.\n3. Run convert_captions_to_json once: source is the tag-format type carrying the WD14 tags, target is the JSON type, unassigned_field is tags, and quality, artist and nl are constants (empty strings unless I gave values below). Declare count, character and series as string normally, but as array if one image can carry several such tags at once (say 1girl plus 1boy), so no image gets skipped. Images that already have a non-empty target file are skipped unless you set overwrite.\n4. Afterwards report the tags that fell into the catch-all (unassigned_tags_seen); if any clearly belong in appearance or environment, fix them with a follow-up restructure_json_captions assign pass.\n\nDo not loop write_caption_file to write JSON image by image.';

  @override
  String get wd14FromAnimaTagPresetTitle => 'Anima Tag to WD14 tags';

  @override
  String get wd14FromAnimaTagPresetBody =>
      'Convert this dataset\'s Anima Tag captions back into plain WD14 tag captions for LoRA training.\n\nWD14 is a tagger, not a caption format, so there is no official field order to restore. What the trainers and the prompt parser actually require is this:\n- A flat comma-separated danbooru tag list and nothing else. The natural-language sentence is dropped, not folded into tags — the Anima Tag file keeps it, the WD14 file must not have it.\n- No @ on artist tags. That prefix is Anima\'s; a danbooru artist tag is just the name.\n- Parentheses inside a tag are escaped with backslashes: hatsune miku (racing) becomes hatsune miku \\(racing\\). Unescaped parentheses are attention syntax to the prompt parser, so an unescaped character variant silently reweights the prompt instead of naming the character.\n- One spelling style across the whole dataset — underscores everywhere or spaces everywhere, never mixed. Keep whichever style the dataset already uses.\n- Drop the Anima quality, rating and year vocabulary: newest, recent, mid, early, old, year followed by a number, safe, sensitive, nsfw, explicit, masterpiece, best quality, good quality, normal quality and the whole score_ series. Quality is added at inference time; a LoRA that learned it cannot be asked for anything else.\n- Drop meta tags if this dataset carries any: highres, absurdres, commentary, commentary request, translated, annotated, artist name, signature, watermark, username, web address.\n- The trigger word, if this dataset has one, goes first in every caption. Trainers protect the leading tokens with keep_tokens and shuffle the rest, which is also why the order of everything after it barely matters — keep the Anima ordering rather than inventing a new one.\n\nSteps:\n1. Run get_dataset_overview and say which type is the Anima Tag source and which is the tag-format target. If no tag-format type exists, stop and tell me to add one in the caption type settings first.\n2. Run get_tag_stats and show me, before the first write, two lists: every tag you are going to drop, and every tag you are going to respell (@ stripped, parentheses escaped, spelling style normalised). That list is the whole conversion — I want to check it once rather than audit hundreds of captions afterwards.\n3. Then run convert_captions_to_tags ONCE for the whole dataset: source is the Anima Tag type, target is the tag type, drop carries the list from step 2, rename maps each @artist tag to its plain name, spacing pins one spelling style, parentheses is escape, and prepend is the trigger word if I gave you one. Every rule above is dataset-wide, so this is one call — do not loop write_caption_file, do not look at the images, and do not call the tagger.\n4. Read the result back to me: written, skipped, descriptions_dropped, and the dropped_tags / renamed_tags counts. A drop rule missing from dropped_tags matched nothing — check it for a typo rather than assuming the dataset had none.\n\nTrigger word, if this dataset has one: ';

  @override
  String get animaTagPresetTitle => 'WD14 tags to Anima Tag';

  @override
  String get animaTagPresetBody =>
      'Convert this dataset\'s WD14 tag captions into Anima Tag captions — one line of tags in the official order, then a period, then a natural-language description.\n\nThe order, one bucket per position: 1 quality (newest, safe), 2 count (1girl, 2boys, no humans), 3 character, 4 series, 5 artist, 6 appearance (hair, eyes, body, clothing, accessories), 7 tags (actions, expressions, composition, viewpoint and everything else — the catch-all), 8 environment (indoors/outdoors, sky, lighting, scenery), then the sentence. Every artist tag must carry an @ prefix — without it the artist tag does almost nothing. Keep quality to newest and safe only; the rest of the quality vocabulary belongs in inference prompts, not in training captions.\n\nSteps:\n1. Run get_dataset_overview and confirm a caption type whose format is animaTag exists; if not, stop and tell me to add one in the caption type settings first. Say which type holds the WD14 tags (the source) and which is the Anima Tag type (the target).\n2. Run get_tag_stats and sort every tag into buckets 1-8. Anything you are unsure about goes into 7, the catch-all. Do not invent a character, series or artist name — use only what I give you below or what the tags already say.\n3. If the Anima Tag type IS the active type, so its own files already hold the WD14 tags, convert the whole dataset with the batch tools rather than image by image: one edit_captions call whose rename maps each artist tag to itself with an @ prefix (e.g. \"someArtist\": \"@someArtist\") and whose add is newest and safe with add_index 0, then one sort_captions_everywhere whose priority list is buckets 1-8 flattened in that order with unlisted set to end. A natural-language tail is never a tag, so these tools cannot disturb it.\n4. If the Anima Tag type is a SEPARATE file from the WD14 one, do the same thing with one convert_captions_to_tags call instead: source is the WD14 type, target is the Anima Tag type, priority is buckets 1-8 flattened, rename gives each artist tag its @ prefix, and prepend is newest and safe. Do not loop write_caption_file — the ordering is a dataset-wide rule, not a per-image judgement.\n5. The description comes last, after a period and a space. Write it only for images you have actually looked at with view_image: one or two sentences on subject, pose and setting, in plain prose and with no tag list in it. If you cannot see the images, leave the sentence off and tell me so — a caption without one is still valid Anima Tag.\n6. When you are done, report how many tags landed in each bucket and list everything left in the catch-all so I can check it.\n\nWhat I already know — character: ; series: ; artist: ';

  @override
  String get animaJsonReorderPresetTitle => 'Reorder Anima JSON fields';

  @override
  String get animaJsonReorderPresetBody =>
      'Reorder this dataset\'s Anima JSON captions into the standard field order: quality, count, character, series, artist, appearance, tags, environment, nl (the render order — nl always last).\n\nSteps:\n1. Run inspect_json_captions on the JSON caption type to see which keys actually exist, how many tags each holds and which key orders occur; plan from that result, never from memory.\n2. Run restructure_json_captions once: declare fields in the order above; same-named keys route automatically, use from to rename or merge; declare nl as preserve so it is copied verbatim; use tags as unassigned_field. Any extra keys the dataset carries either merge into a matching field via from, or keep their name placed after environment and before nl. Declare a field as string only when inspect shows at most one tag per image under it — otherwise use array.\n3. Keep drop_empty false so every image keeps the same shape; use tag_priority if some tags should come first inside a field.\n4. Afterwards report written/unchanged/failed counts plus anything in unrouted_keys_seen and unassigned_tags_seen.\n\nDo not rewrite images one by one with write_caption_file.';

  @override
  String get batchTagModeSheet => 'Sheet';

  @override
  String get batchTagModeSheetDesc =>
      'Rebuilds every caption from a saved character sheet: the trigger word and fixed traits always, outfit items only where the tagger saw them, and the tagger\'s expression / background / pose / framing kept as-is.';

  @override
  String get batchTagRulesLabel => 'Rule set';

  @override
  String get batchTagRulesHint => 'Pick a rule set';

  @override
  String get batchTagRulesUnnamed => 'Unnamed rule set';

  @override
  String get batchTagRulesEmpty =>
      'No rule sets yet. Run the character sheet skill in the assistant first — it produces the rules this mode applies.';

  @override
  String batchTagRulesSummary(int identity, int garments, int conflicts) {
    return '$identity fixed traits · $garments outfit items · $conflicts always removed';
  }

  @override
  String get batchTagEvidenceThreshold => 'Outfit evidence threshold';

  @override
  String get batchTagEvidenceThresholdDesc =>
      'Lower than the tagger\'s own threshold on purpose: the sheet already says the character wears these, so a faint sighting is more likely real than invented. Raise it to the tagger\'s threshold to disable the allowance.';

  @override
  String get batchTagSheetOverwriteWarning =>
      'Captions are rebuilt, not merged — existing tags are replaced. One undo reverts the whole run.';

  @override
  String get mergeRulesApplyHint =>
      'To apply these across the dataset, open batch tagging and pick the \"Sheet\" mode.';

  @override
  String get agentSkillsSection => 'Built-in skills';

  @override
  String get characterSheetSkill => 'Character sheet tagging…';

  @override
  String get characterSheetTitle => 'Character sheet tagging';

  @override
  String get characterSheetIntro =>
      'The assistant samples the dataset with the tagger and works out how your fixed tags combine with what the tagger sees. It produces merge rules for you to review — no caption is written in this step.';

  @override
  String get characterSheetName => 'Rule set name';

  @override
  String get characterSheetNameHint => 'e.g. the character\'s name';

  @override
  String get characterSheetTrigger => 'Trigger word';

  @override
  String get characterSheetTriggerHint =>
      'written as the first tag of every caption';

  @override
  String get characterSheetIdentity => 'Fixed traits';

  @override
  String get characterSheetIdentityHint =>
      'hair colour, hairstyle, breast size, eyes… written on every image';

  @override
  String get characterSheetGarments => 'Outfit';

  @override
  String get characterSheetGarmentsHint =>
      'dress, gloves, boots, accessories… written only where the tagger saw them';

  @override
  String get characterSheetExtra => 'Additional requirements (optional)';

  @override
  String get characterSheetExtraHint =>
      'leave empty to go entirely by the tagger\'s output';

  @override
  String get characterSheetSampleSize => 'Sample size';

  @override
  String get characterSheetSampleSizeSuffix => 'images';

  @override
  String get characterSheetStart => 'Start';

  @override
  String get characterSheetTagsHelp => 'One per line, or comma-separated.';

  @override
  String get characterSheetSummaryTitle => 'Character sheet tagging (planning)';

  @override
  String characterSheetSummarySample(int count) {
    return 'Sampling $count images';
  }

  @override
  String get mergeRulesTitle => 'Merge rules';

  @override
  String mergeRulesSampled(int count) {
    return 'from $count sampled images';
  }

  @override
  String get mergeRulesTrigger => 'Trigger word';

  @override
  String get mergeRulesIdentity => 'Always written';

  @override
  String get mergeRulesConflict => 'Always removed';

  @override
  String get mergeRulesGarments => 'Outfit, gated by the tagger';

  @override
  String get mergeRulesPassthrough => 'Kept from the tagger';

  @override
  String get mergeRulesNotes => 'Notes';

  @override
  String get mergeRulesNeverWritten =>
      'no evidence in the sample — never written';

  @override
  String mergeRulesEvidence(String tags) {
    return 'when the tagger says: $tags';
  }

  @override
  String get llmSection => 'AI Assistant (LLM)';

  @override
  String get llmActiveProfile => 'Active backend';

  @override
  String get llmActiveProfileDesc =>
      'Which configured LLM backend the assistant talks to';

  @override
  String get llmNoProfiles => 'None configured';

  @override
  String get llmManageProfiles => 'Backends';

  @override
  String get llmManageProfilesDesc =>
      'Add, edit, test and remove LLM backend configurations';

  @override
  String get llmManageAction => 'Manage';

  @override
  String get llmProfilesTitle => 'LLM Backends';

  @override
  String get llmDetect => 'Detect';

  @override
  String get llmDetectTitle => 'Detect endpoint capabilities';

  @override
  String get llmDetectIntro =>
      'Reads what the endpoint publishes about itself, then sends one small request that makes the server state its own limits. Nothing is written to your settings until you apply it.';

  @override
  String get llmDetectRun => 'Start';

  @override
  String get llmDetectRerun => 'Run again';

  @override
  String get llmDetectApply => 'Apply to settings';

  @override
  String get llmDetectRunning => 'Detecting…';

  @override
  String get llmDetectStop => 'Stop';

  @override
  String get llmDetectNothingFound =>
      'The endpoint published no limits and did not state any. The values in the form are unchanged.';

  @override
  String llmDetectFoundContext(int tokens) {
    return 'Context window: $tokens tokens';
  }

  @override
  String llmDetectFoundOutput(int tokens) {
    return 'Max output: $tokens tokens';
  }

  @override
  String get llmDetectEvidenceListing => 'from the model listing';

  @override
  String get llmDetectEvidenceBackend => 'from the backend\'s own API';

  @override
  String get llmDetectEvidenceError =>
      'stated by the server when refusing a request';

  @override
  String get llmDetectEvidenceMeasured => 'measured directly';

  @override
  String get llmDetectStepListing => 'Model listing';

  @override
  String get llmDetectStepBackendApi => 'Backend API';

  @override
  String get llmDetectStepErrorProbe => 'Limit probe';

  @override
  String get llmDetectStepCalibration => 'Token calibration';

  @override
  String get llmDetectStepTruncation => 'Silent truncation check';

  @override
  String get llmDetectStatusRunning => 'running';

  @override
  String get llmDetectStatusDone => 'done';

  @override
  String get llmDetectStatusSkipped => 'no result';

  @override
  String get llmDetectStatusFailed => 'failed';

  @override
  String get llmDetectTruncationOption => 'Also check for silent truncation';

  @override
  String llmDetectTruncationOptionDesc(int tokens) {
    return 'Sends one large prompt and compares the token count the server reports back. This is the only way to catch a backend that accepts an over-long prompt and quietly drops part of it. Costs about $tokens input tokens.';
  }

  @override
  String llmDetectTruncationDetected(int tokens) {
    return 'Silent truncation: the server accepted the prompt but only counted $tokens tokens. Content past that point is dropped without an error.';
  }

  @override
  String get llmDetectTruncationNotDetected =>
      'No truncation seen at the size tested. That is not proof the endpoint is clean — some servers report the count from before truncating.';

  @override
  String get llmDetectNotes => 'Diagnostics';

  @override
  String get llmMeasuredBadge => 'Detected';

  @override
  String llmMeasuredSummary(String date, String context, String output) {
    return 'Detected $date: context $context, max output $output';
  }

  @override
  String get llmMeasuredTruncationWarning =>
      'This endpoint was seen dropping part of an over-long prompt without reporting an error.';

  @override
  String get llmProviderLabel => 'PROVIDER';

  @override
  String get llmAddProvider => 'Add provider';

  @override
  String get llmAddModel => 'Add model';

  @override
  String get llmDeleteModel => 'Delete model';

  @override
  String get llmEditProvider => 'Edit';

  @override
  String get llmDisplayName => 'Display name';

  @override
  String get llmVisionBadge => 'Vision';

  @override
  String llmInheritsFromProvider(String name) {
    return 'URL and key come from the provider \"$name\".';
  }

  @override
  String get llmPricingTitle => 'Pricing (per Mtoken)';

  @override
  String get llmPricingNote =>
      'Used for usage accounting only; never sent with requests.';

  @override
  String get llmPriceInput => 'Input';

  @override
  String get llmPriceOutput => 'Output';

  @override
  String get llmPriceCacheRead => 'Cache read';

  @override
  String get llmPriceCacheWrite => 'Cache write';

  @override
  String get llmNewProfileName => 'New backend';

  @override
  String get llmSelectProfileHint =>
      'Select a backend on the left, or add a new one.';

  @override
  String get llmProfileName => 'Name';

  @override
  String get llmPreset => 'Preset';

  @override
  String get llmKindOpenAi => 'OpenAI-compatible';

  @override
  String get llmKindAnthropic => 'Anthropic';

  @override
  String get llmBaseUrl => 'Base URL';

  @override
  String get llmApiKey => 'API Key';

  @override
  String get llmApiKeyPlaintextNote =>
      'Stored as plain text in local settings. Changing the scheme, host or port clears the key.';

  @override
  String get llmModel => 'Model';

  @override
  String get llmContextWindow => 'Context window';

  @override
  String get llmMaxOutput => 'Max output';

  @override
  String get llmTemperature => 'Temperature';

  @override
  String get llmSupportsVision => 'Vision (multimodal)';

  @override
  String get llmSupportsVisionDesc =>
      'Enable if the model accepts images; unlocks image tools in later phases';

  @override
  String get llmFetchModels => 'Fetch model list';

  @override
  String get llmNoModelsFound => 'The server returned no models';

  @override
  String get llmTestConnection => 'Test connection';

  @override
  String llmTestOk(int ms) {
    return 'Connection OK ($ms ms)';
  }

  @override
  String llmTestFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get llmDeleteConfirmTitle => 'Delete backend';

  @override
  String llmDeleteConfirmContent(String name) {
    return 'Delete \"$name\"? This cannot be undone.';
  }

  @override
  String get tagWikiAction => 'Danbooru wiki';

  @override
  String get tagPostsAction => 'Danbooru posts';

  @override
  String get tagWikiTooltip => 'Open the danbooru wiki (F1)';

  @override
  String get tagTranslateAction => 'Add a translation';

  @override
  String get tagEditTranslation => 'Edit the translation';

  @override
  String get tagNotInDictionary => 'Not in the tag dictionary';

  @override
  String tagPostCount(int count) {
    return '$count posts on danbooru';
  }

  @override
  String tagSuggestionAlias(String alias) {
    return 'alias: $alias';
  }

  @override
  String tagSuggestionLocalUsed(int count) {
    return 'your tag · $count images in this dataset';
  }

  @override
  String get tagSuggestionLocalLibrary => 'your tag · from the tag library';

  @override
  String get tagSuggestionCustom => 'added by hand';

  @override
  String tagNotInDictionaryUsed(int count) {
    return 'Not in the tag dictionary · $count images in this dataset';
  }

  @override
  String get tagDictionaryTitle => 'Tag dictionary';

  @override
  String get tagDictionaryDesc =>
      'Suggests danbooru tags while you type in the caption editor';

  @override
  String get tagDictionaryStatusLoading => 'Loading…';

  @override
  String tagDictionaryStatusBundled(int count) {
    return 'Built-in · $count tags';
  }

  @override
  String tagDictionaryStatusFull(int count) {
    return 'Full · $count tags';
  }

  @override
  String get tagDictionaryFullTitle => 'Full danbooru dictionary';

  @override
  String get tagDictionaryFullDesc =>
      'Downloads the top 100k tags with aliases, artists and copyrights (~3.5 MB)';

  @override
  String get tagDictionaryDownloadAction => 'Download';

  @override
  String get tagDictionaryRemoveAction => 'Remove';

  @override
  String get tagDictionaryDownloading => 'Downloading…';

  @override
  String tagDictionaryDownloadFailed(String error) {
    return 'Download failed: $error';
  }

  @override
  String get tagGlossTitle => 'Tag translations';

  @override
  String get tagGlossDesc =>
      'Shows a translation beside each tag, in the app\'s language. Display only — never written into a caption';

  @override
  String get tagGlossModeOff => 'Off';

  @override
  String get tagGlossModeInline => 'Beside the tag';

  @override
  String get tagGlossModeTooltip => 'On hover only';

  @override
  String get tagDictionaryManageTitle => 'Edit dictionary';

  @override
  String get tagDictionaryManageDesc =>
      'Translate tags, add tags danbooru does not have, import or export a glossary';

  @override
  String get tagDictionaryOpenAction => 'Open dictionary';

  @override
  String get dictManagerTitle => 'Tag dictionary';

  @override
  String dictManagerCounts(
    String locale,
    int builtin,
    int custom,
    int translated,
  ) {
    return '$locale · $builtin built in, $custom added, $translated translated';
  }

  @override
  String dictGlossaryError(String message) {
    return 'Glossary file could not be read: $message';
  }

  @override
  String get dictSearchHint => 'Search a tag or a translation';

  @override
  String get dictGlossaryEmpty =>
      'Nothing translated yet. Search for a tag to give it a translation.';

  @override
  String get dictNoResults => 'No matching tag or translation';

  @override
  String get dictSelectHint => 'Pick a tag on the left to translate it.';

  @override
  String get dictTranslationLabel => 'Translation';

  @override
  String get dictTranslationHint => 'Shown beside the tag in the UI';

  @override
  String get dictNoteLabel => 'Note';

  @override
  String get dictNoteHint =>
      'What the tag actually means, when the translation alone is ambiguous';

  @override
  String get dictDeleteHint =>
      'An empty field is not saved; use the button below to delete a translation.';

  @override
  String get dictDeleteTranslationAction => 'Delete translation';

  @override
  String dictDeleteTranslationConfirm(String tag) {
    return 'Delete the translation for \"$tag\"? The tag goes back to showing its own name.';
  }

  @override
  String dictRemoveCustomConfirm(String tag) {
    return 'Remove \"$tag\" from the dictionary? It will no longer be offered in autocomplete; its translation is kept.';
  }

  @override
  String get dictCustomBadge => 'added';

  @override
  String get dictOrphanBadge => 'unknown tag';

  @override
  String dictCategoryAndCount(String category, int count) {
    return '$category · $count posts';
  }

  @override
  String get dictCategoryGeneral => 'General';

  @override
  String get dictCategoryArtist => 'Artist';

  @override
  String get dictCategoryCopyright => 'Copyright';

  @override
  String get dictCategoryCharacter => 'Character';

  @override
  String get dictCategoryMeta => 'Meta';

  @override
  String get dictSourceManual => 'Written by hand';

  @override
  String get dictSourceLlm => 'From the assistant';

  @override
  String get dictSourceDanbooru => 'From the danbooru wiki';

  @override
  String get dictRemoveCustomAction => 'Remove from dictionary';

  @override
  String get dictAddTagNameLabel => 'Tag name';

  @override
  String get dictAddTagNameHint => 'danbooru spelling, e.g. my_character_(oc)';

  @override
  String get dictAddTagCategoryLabel => 'Category';

  @override
  String dictAddTagExists(String tag) {
    return '\"$tag\" is already in the dictionary';
  }

  @override
  String get dictImportAction => 'Import';

  @override
  String get dictExportAction => 'Export';

  @override
  String dictImportSummary(int written, int skipped) {
    return 'Imported $written translations, skipped $skipped';
  }

  @override
  String get dictClearAiAction => 'Clear AI translations';

  @override
  String get dictClearAiTitle => 'Clear AI translations';

  @override
  String dictClearAiConfirm(int count) {
    return 'Delete $count translations produced by the assistant? Ones you wrote by hand are kept.';
  }

  @override
  String dictClearAiDone(int count) {
    return 'Deleted $count translations';
  }

  @override
  String get dictClearAiNone => 'No assistant translations to clear';

  @override
  String get dictFooterHint =>
      'One glossary per app language · added tags and translations stay on this machine';

  @override
  String get dictOpenTooltip => 'Open the tag dictionary';

  @override
  String get dictFilterAll => 'All';

  @override
  String dictFilterCustom(int count) {
    return 'Added $count';
  }

  @override
  String get dictUntranslated => 'Untranslated';

  @override
  String get dictNewTagAction => 'New tag';

  @override
  String get dictFetchSourceName => 'danbooru';

  @override
  String get dictOrderAlpha => 'A–Z';

  @override
  String get dictOrderUsage => 'By usage';

  @override
  String get dictDatasetOnly => 'This dataset only';

  @override
  String get dictOrderRelevance => 'By relevance';

  @override
  String dictResultCount(int count) {
    return '$count results';
  }

  @override
  String get dictCustomEmpty =>
      'No tags added yet. Use \"New tag\" for characters or private tags the built-in dictionary does not have.';

  @override
  String get dictUntranslatedEmpty => 'Nothing left to translate.';

  @override
  String get dictCollectAction => 'Add';

  @override
  String dictCollectedCount(int count) {
    return 'Added $count tags to the dictionary';
  }

  @override
  String dictMissingTitle(int count) {
    return '$count tags are not in the dictionary';
  }

  @override
  String get dictMissingDesc =>
      'They render untranslated; adding them makes them translatable and completable';

  @override
  String get dictMissingIgnore => 'Ignore';

  @override
  String get dictMissingCollectAll => 'Add all as custom';

  @override
  String dictMissingUsage(int count) {
    return '$count images';
  }

  @override
  String dictMissingMore(int count) {
    return '$count more';
  }

  @override
  String get dictAliasesLabel => 'Aliases';

  @override
  String get dictAliasesHint =>
      'searching these spellings finds this entry too';

  @override
  String get dictAiTranslateAction => 'Translate with AI';

  @override
  String get dictAiTranslating => 'Translating…';

  @override
  String dictAiTranslateFailed(String error) {
    return 'AI translation failed: $error';
  }

  @override
  String get dictRevertAction => 'Revert';

  @override
  String dictSourceBecomes(String source) {
    return 'saving makes it \"$source\"';
  }

  @override
  String get dictUsageLabel => 'Used in this dataset';

  @override
  String dictUsageValue(int count, int percent) {
    return '$count images · $percent%';
  }

  @override
  String get dictUnknownTagHint => 'not in the dictionary';

  @override
  String get dictNewTagTitle => 'New custom tag';

  @override
  String get dictNewTagDesc =>
      'For characters, styles or private tags the built-in dictionary does not have';

  @override
  String get dictNewTagSpellingHint =>
      'danbooru spelling: lower case, underscores';

  @override
  String dictNewTagSpellingPreview(String name) {
    return 'stored as $name';
  }

  @override
  String get dictNewTagAliasesLabel => 'Aliases (optional, comma separated)';

  @override
  String get dictNewTagAliasesHint => 'prettysammy, sammy';

  @override
  String get dictNewTagAutocompleteTitle => 'Offer in autocomplete';

  @override
  String get dictNewTagAutocompleteDesc =>
      'Suggested alongside built-in tags in tag fields';

  @override
  String get dictNewTagExistsHint =>
      'A tag the dictionary already has is not added twice';

  @override
  String get dictNewTagSubmit => 'Add';

  @override
  String get dictFetchAction => 'Fetch from danbooru';

  @override
  String get dictFetching => 'Fetching…';

  @override
  String get dictFetchPromptLabel => 'Tag name or danbooru URL';

  @override
  String get dictFetchPromptHint =>
      'long_hair, or a link you copied from danbooru';

  @override
  String get dictFetchPromptNote =>
      'A wiki page, a post search or a tag listing URL all work. Reads danbooru\'s public API — nothing is sent anywhere.';

  @override
  String dictFetchFailed(String error) {
    return 'Lookup failed: $error';
  }

  @override
  String dictFetchUnknown(String tag) {
    return 'danbooru has no tag called \"$tag\"';
  }

  @override
  String dictFetchedHeader(String category, int count) {
    return 'danbooru: $category · $count posts';
  }

  @override
  String get dictFetchOtherNames => 'Other names on danbooru';

  @override
  String get dictFetchUseAsTranslation => 'Use as the translation';

  @override
  String get dictFetchWikiLabel => 'From the wiki';

  @override
  String get dictFetchUseAsNote => 'Use as the note';

  @override
  String get dictFetchNoWiki => 'This tag has no wiki page.';

  @override
  String get dictFetchAddAction => 'Add to the dictionary';

  @override
  String get dictFetchPrivacyNote =>
      'Reads the public API only; nothing is uploaded';

  @override
  String get dictFetchLookupAction => 'Look up';

  @override
  String get dictFetchWillWrite => 'Will write';

  @override
  String get dictFetchFieldPostCount => 'Post count';

  @override
  String get dictFetchKeepsEdits =>
      '· your own translation and note are never overwritten';

  @override
  String get dictFetchAlreadyKnown => 'The dictionary already has this tag.';

  @override
  String get dictFetchWriteAction => 'Write to dictionary';

  @override
  String get dictFetchOpenAction => 'Go to the tag';

  @override
  String dictFetchAdded(String tag) {
    return 'Added to the dictionary: $tag';
  }

  @override
  String get dictDanbooruUpdateAction => 'Update from danbooru';

  @override
  String dictDanbooruUpdateDone(String tag) {
    return 'Updated $tag from danbooru';
  }

  @override
  String dictDanbooruMarkedMissing(String tag) {
    return 'danbooru has no tag called \"$tag\" — marked, so batch updates skip it';
  }

  @override
  String get dictBatchAction => 'Danbooru batch update';

  @override
  String get dictBatchTitle => 'Batch update from danbooru';

  @override
  String get dictBatchDesc =>
      'Fetches other names and the wiki excerpt for every listed tag danbooru has not been asked about yet. Other names join the tag\'s aliases and the wiki excerpt fills an empty note — existing text is never overwritten.';

  @override
  String get dictBatchScopeNote =>
      'Covers the tags the list on the left is currently showing.';

  @override
  String dictBatchPending(int count) {
    return '$count tags to fetch';
  }

  @override
  String dictBatchCached(int count) {
    return '$count already have danbooru info';
  }

  @override
  String dictBatchMissing(int count) {
    return '$count marked as not on danbooru — skipped';
  }

  @override
  String get dictBatchNothing => 'Every listed tag already has danbooru info.';

  @override
  String get dictBatchRateNote =>
      'Tags are fetched one at a time with a short pause between requests; a long list takes a while.';

  @override
  String get dictBatchStart => 'Start';

  @override
  String get dictBatchStop => 'Stop';

  @override
  String dictBatchRunning(int done, int total, String tag) {
    return 'Updating $done/$total: $tag';
  }

  @override
  String dictBatchSummary(int updated, int missing, int failed) {
    return 'Done: $updated updated, $missing not on danbooru, $failed failed';
  }

  @override
  String dictBatchStopped(String error) {
    return 'Stopped: $error';
  }

  @override
  String get dataSection => 'Data';

  @override
  String get dataExportTitle => 'Export data';

  @override
  String get dataExportDesc =>
      'Save your AI backends, tag library and prompt presets to one file';

  @override
  String get dataExportAction => 'Export…';

  @override
  String get dataImportTitle => 'Import data';

  @override
  String get dataImportDesc =>
      'Restore from an export. If the provider origin changes and the file has no matching API key, the old key is cleared. Enter the key for the new address.';

  @override
  String get dataImportAction => 'Import…';

  @override
  String get dataExportDialogTitle => 'Export data';

  @override
  String get dataExportPick => 'Choose what to write to the file.';

  @override
  String get dataExportExcludes =>
      'The built-in and downloaded danbooru dictionaries are left out — the app can fetch those again.';

  @override
  String get dataExportApiKeys => 'Include API keys';

  @override
  String get dataExportApiKeysHint =>
      'They are written as plain text. Keep the file somewhere private.';

  @override
  String get dataExportConfirm => 'Export';

  @override
  String get dataSectionLlm => 'AI backends';

  @override
  String dataSectionLlmSummary(int providers, int models) {
    return '$providers backends · $models models';
  }

  @override
  String get dataSectionTagLibrary => 'Tag library';

  @override
  String dataSectionTagLibrarySummary(
    int tags,
    int groups,
    int custom,
    int translations,
    int records,
  ) {
    return '$tags tags · $groups groups · $custom custom tags · $translations translations · $records danbooru records';
  }

  @override
  String get dataSectionPresets => 'Prompt presets';

  @override
  String dataSectionPresetsSummary(int count) {
    return '$count presets';
  }

  @override
  String get dataSectionMissing => 'Not in this file';

  @override
  String get dataImportDialogTitle => 'Import data';

  @override
  String dataImportSource(String version, String date) {
    return 'Written by version $version on $date';
  }

  @override
  String get dataImportNoKeys =>
      'This file contains no API keys. Local keys are retained only for the same origin.';

  @override
  String get dataImportMode => 'When something already exists';

  @override
  String get dataImportModeMerge => 'Keep what is here';

  @override
  String get dataImportModeOverwrite => 'Use the file\'s version';

  @override
  String get dataImportModeHint =>
      'If provider addresses differ in scheme, host or port, only the key belonging to the chosen address is used. You may need to enter it again.';

  @override
  String get dataImportConfirm => 'Import';

  @override
  String get dataImportDoneTitle => 'Import finished';

  @override
  String get dataImportNothingChanged =>
      'Everything in the file was already here.';

  @override
  String dataImportReportLlm(int added, int updated, int models) {
    return 'AI backends: $added added, $updated updated, $models models added';
  }

  @override
  String dataImportReportLibrary(
    int tags,
    int groups,
    int custom,
    int translations,
    int records,
  ) {
    return 'Tag library: $tags tags, $groups groups, $custom custom tags, $translations translations, $records danbooru records';
  }

  @override
  String dataImportReportPresets(int added, int updated) {
    return 'Prompt presets: $added added, $updated updated';
  }

  @override
  String get dataExportPartial => 'Partial export';

  @override
  String get dataExportSkippedGlossaries => 'Skipped glossaries';

  @override
  String get dataExportBadGlossary => 'Invalid or unsupported format';

  @override
  String get dataExportUnreadableGlossary => 'Cannot read file';

  @override
  String get dataExportGlossaryScanFailed => 'Cannot list glossary files';

  @override
  String get historyOutsideScope =>
      'This operation includes files outside the selected folder. Switch to all folders to retry.';

  @override
  String get imageProcessingHistoryWarning =>
      'Replacing originals and undoing a replacement clear caption undo and redo history.';

  @override
  String get imageProcessingDerivedUndo =>
      'Remove generated files from the separate dataset. Originals and caption history are preserved.';

  @override
  String get imageProcessingSidecarWarning =>
      'All same-stem non-image files, including CSV and log files, follow the image. Matching ignores case.';

  @override
  String get imageProcessingTitle => 'Image preprocessing';

  @override
  String get imageProcessingReview => 'Prepare and review';

  @override
  String get imageProcessingImages => 'images';

  @override
  String get imageProcessingCaptions => 'sidecars';

  @override
  String get imageProcessingReplaceWarning =>
      'Replace originals. Recoverable backups will be kept in .dataset-toolkit.';

  @override
  String get imageProcessingCopyWarning =>
      'Create a separate dataset. Originals remain unchanged.';

  @override
  String get imageProcessingCaptionWarning =>
      'Captions are copied unchanged. Review captions after cropping or removing backgrounds. JPEG and padding use white in this dialog.';

  @override
  String get imageProcessingForegroundWarning =>
      'Uses foreground mask bounds, not named-object detection. Preview shows up to four samples; inspect all outputs before training.';

  @override
  String get imageProcessingBefore => 'Before';

  @override
  String get imageProcessingAfter => 'After';

  @override
  String get imageProcessingApprove => 'Approve this plan';

  @override
  String get imageProcessingScope =>
      'Processes the active folder scope (up to 200 images). Narrow the folder scope for larger datasets.';

  @override
  String get imageProcessingResize => 'Resize';

  @override
  String get imageProcessingWidth => 'Width';

  @override
  String get imageProcessingHeight => 'Height';

  @override
  String get imageProcessingFit => 'Fit within dimensions';

  @override
  String get imageProcessingCenterCrop => 'Fill dimensions and center crop';

  @override
  String get imageProcessingPad => 'Fit and pad with white';

  @override
  String get imageProcessingPrefix => 'Rename as prefix_00001, … (optional)';

  @override
  String get imageProcessingCrop => 'Crop x, y, width, height (optional)';

  @override
  String get imageProcessingUpscale => 'Allow upscaling';

  @override
  String get imageProcessingLoadModels => 'Load AI foreground models';

  @override
  String get imageProcessingRemoveBackground => 'Remove background';

  @override
  String get imageProcessingCropForeground => 'Crop around foreground';

  @override
  String get imageProcessingReplace =>
      'Replace originals instead of creating a separate dataset';

  @override
  String get imageProcessingOperationId =>
      'Operation ID (also works after restart)';

  @override
  String get imageProcessingUndo => 'Undo / recover this operation';

  @override
  String get imageProcessingOriginal =>
      'Keep original bytes (rename / copy only)';

  @override
  String get imageProcessingSaved => 'Find saved operations';

  @override
  String get llmProtocol => 'Protocol';

  @override
  String get llmEffort => 'Reasoning effort';

  @override
  String get llmEffortDefault => 'Endpoint default';

  @override
  String get llmEffortOff => 'Off';

  @override
  String get llmReasoningDialect => 'Reasoning parameters';

  @override
  String get llmReasoningDisabled => 'Do not send reasoning parameters';
}
