import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/caption_type.dart';
import '../../services/preview_window_launcher.dart';
import '../../services/settings_service.dart';
import '../../state/agent_chat_state.dart';
import '../../state/ai_tagger_state.dart';
import '../../state/app_state.dart';
import '../../state/batch_tag_state.dart';
import '../../state/dataset_state.dart';
import '../../state/editor_session.dart';
import '../../state/image_operation_state.dart';
import '../../state/tag_ops.dart';
import '../../state/workbench_layout.dart';
import '../../utils/platform_shortcuts.dart';
import '../../widgets/resize_handle.dart';
import '../dialogs/tag_dictionary_dialog.dart';
import '../panels/agent_dock.dart';
import '../panels/assets_panel.dart';
import '../panels/caption_panel.dart';
import '../panels/preview_panel.dart';
import '../panels/tag_library_panel.dart';
import 'icon_nav_rail.dart';
import 'shortcut_relay.dart';
import 'status_bar.dart';
import 'workbench_top_bar.dart';

/// The main editing surface: assets panel, inline preview + caption editor,
/// and the tag library, wired to the shared [DatasetState] / [EditorSession].
class WorkbenchView extends StatefulWidget {
  const WorkbenchView({super.key});

  @override
  State<WorkbenchView> createState() => _WorkbenchViewState();
}

class _WorkbenchViewState extends State<WorkbenchView> {
  // Side panels stay usable within these bounds; the center column always
  // keeps at least [_centerMinWidth] for the preview and editor.
  static const double _panelMinWidth = 200;
  static const double _panelMaxWidth = 480;
  static const double _centerMinWidth = 320;
  static const double _handleWidth = 7;
  // Vertical split of the center column: both panes keep a usable minimum.
  static const double _previewMinHeight = 160;
  static const double _captionMinHeight = 150;

  final DatasetState _dataset = DatasetState();
  late final EditorSession _session = EditorSession(store: _dataset.store);
  // Both need the settings store from AppState, so initState builds them
  // once the provider is reachable.
  late final AiTaggerState _aiTagger;
  late final TagOps _tagOps = TagOps(
    dataset: _dataset,
    // Flush pending editor changes before any batch rewrite so they can't be
    // overwritten, then reload the open image if the batch touched it.
    beforeMutate: () async {
      if (!await _session.flush()) {
        throw RewriteFailure(
          captionPath: _session.captionPath,
          error: _session.lastError ?? 'Cannot save pending caption edits',
        );
      }
    },
    onCaptionsChanged: _reloadSessionIfTouched,
  );
  late final BatchTagState _batchTag;
  final PreviewWindowLauncher _previewWindow = PreviewWindowLauncher();
  final FocusNode _libraryFilterFocus = FocusNode();
  final ShortcutRelay _shortcutRelay = ShortcutRelay();
  final WorkbenchLayout _layout = WorkbenchLayout();
  late final AppState _appState;
  late final AgentChatState _agentChat;
  late final ImageOperationState _imageOperations;
  bool _agentOpen = false;
  String? _lastLoadedPath;
  String? _editorScope;
  int _captionRequest = 0;
  // ValueNotifiers, not setState: a resize drag fires per pointer event, and
  // a top-level setState would rebuild every panel on each one. Only the
  // splitter Row listens; the panels are the stable instances below, so the
  // framework skips their subtrees and the drag costs layout alone.
  late final ValueNotifier<double> _leftWidth;
  late final ValueNotifier<double> _rightWidth;
  late final ValueNotifier<double> _centerSplit;
  // Drag anchor: pointer x and panel width at drag start. Widths are computed
  // from the anchor on every update, so events arriving between frames can
  // never be lost to a stale build snapshot.
  double _dragAnchorX = 0;
  double _dragStartWidth = 0;
  double _dragAnchorY = 0;
  double _dragStartTopHeight = 0;

  @override
  void initState() {
    super.initState();
    // Held as a field, not re-read on demand: dispose() unsubscribes from it,
    // and by then the element is deactivated and an ancestor lookup throws.
    final appState = _appState = context.read<AppState>();
    final settings = appState.settingsService;
    _aiTagger = AiTaggerState(settings);
    _batchTag = BatchTagState(
      dataset: _dataset,
      mutationBusy: () => _tagOps.busy || _imageOperations.busy,
      ai: _aiTagger,
      settings: settings,
      beforeMutate: () => _session.flush(),
      // The run rewrites files itself; the finished operation joins the same
      // undo history as the manual batch edits.
      tagOps: _tagOps,
      onCaptionsChanged: _reloadSessionIfTouched,
    );
    _leftWidth = ValueNotifier(appState.leftPanelWidth);
    _rightWidth = ValueNotifier(appState.rightPanelWidth);
    _centerSplit = ValueNotifier(appState.centerSplit);
    _dataset.onCaptionCommitted = _session.acceptCaptionWrite;
    _session.onSaved = (image, text) {
      if (_session.captionPath == _dataset.captionPathFor(image) &&
          _session.format == _dataset.captionFormat) {
        _dataset.updateCaptionText(image, text);
      }
    };
    _dataset.addListener(_onDatasetChanged);
    // Library edits are the other half of the local vocabulary; the dataset
    // half rides along on [_onDatasetChanged].
    appState.addListener(_syncLocalTags);
    // Switching the active caption type (navigator picker or the settings
    // dialog) changes which files the app reads; the scan must follow.
    appState.beforeCaptionTypeChange = _prepareCaptionType;
    appState.beforeSettingsReset = _closeForReset;
    _syncLocalTags();
    _aiTagger.loadSettings();
    // The rule sets live on AppState; BatchTagState only remembers which one
    // was chosen, so it asks for the body at run time.
    _batchTag.resolveRules = (id) {
      for (final r in appState.mergeRuleSets) {
        if (r.id == id) return r;
      }
      return null;
    };
    _batchTag.loadSettings();
    _imageOperations = ImageOperationState(
      dataset: _dataset,
      tagOps: _tagOps,
      serverUrl: () => _aiTagger.serverUrl,
      externalBusy: () => _batchTag.running || _aiTagger.running,
      checkEditor: () {
        if (_session.saveState == SaveState.error) {
          throw StateError(
            _session.lastError ?? 'Cannot save pending caption edits',
          );
        }
      },
      onApplied: (paths) async {
        final selected = _dataset.selectedFile?.path;
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
        _lastLoadedPath = null;
        _aiTagger.clearResults();
        await _refresh();
        if (selected != null && paths.containsKey(selected)) {
          _dataset.select(paths[selected]);
        }
        await _previewWindow.refreshIfOpen(
          _dataset.visibleFiles.map((f) => f.path).toList(),
        );
      },
    );
    _agentChat = AgentChatState(
      app: appState,
      dataset: _dataset,
      tagOps: _tagOps,
      aiTagger: _aiTagger,
      imageOperations: _imageOperations,
    );
    settings.loadAgentPanelOpen().then((value) {
      if (mounted) setState(() => _agentOpen = value);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final appState = context.read<AppState>();
      final directory = appState.browsingDirectory;
      if (directory != null &&
          await _dataset.store.directoryExists(directory) &&
          mounted) {
        await _scan(directory);
      }
    });
  }

  @override
  void dispose() {
    _appState.removeListener(_syncLocalTags);
    _appState.beforeCaptionTypeChange = null;
    _appState.beforeSettingsReset = null;
    _dataset.onCaptionCommitted = null;
    _dataset.removeListener(_onDatasetChanged);
    _imageOperations.dispose();
    _dataset.dispose();
    _session.dispose();
    _aiTagger.dispose();
    _batchTag.dispose();
    _tagOps.dispose();
    _agentChat.dispose();
    _layout.dispose();
    _libraryFilterFocus.dispose();
    _leftWidth.dispose();
    _rightWidth.dispose();
    _centerSplit.dispose();
    super.dispose();
  }

  void _onDatasetChanged() {
    _syncLocalTags();
    final selected = _dataset.selectedFile;
    if (selected != null && selected.path == _session.image?.path) {
      _editorScope = _dataset.activeSubdirectory;
    }
    if (selected?.path == _lastLoadedPath) return;
    _lastLoadedPath = selected?.path;
    _followSelection(selected);
  }

  Future<void> _followSelection(File? selected) async {
    if (selected == null) {
      await _session.unload();
    } else {
      // The dataset's own extension/grammar, not the app state's: a type
      // switch mid-flight must not load the editor in a grammar the scan
      // has not indexed yet.
      await _session.load(
        selected,
        _dataset.captionExtension,
        format: _dataset.captionFormat,
      );
    }
    // The dataset selects optimistically. If the previous caption could not
    // be saved, restore its selection without reloading over the edit.
    if (!mounted || _dataset.selectedPath != selected?.path) return;
    final current = _session.image?.path;
    if (current == selected?.path) {
      _editorScope = _dataset.activeSubdirectory;
    } else if (_session.hasFailedWrite && current != null) {
      _lastLoadedPath = current;
      _dataset.restoreSelection(current, _editorScope);
    }
  }

  List<DatasetTag>? _lastDatasetTags;
  List<String>? _lastLibraryTags;
  int _lastLibraryLength = -1;

  /// Feeds the tag dictionary the vocabulary this user actually writes, so
  /// autocomplete also offers the tags danbooru has never heard of — trigger
  /// words, private character names, project conventions.
  ///
  /// Both sources notify far more often than they change: the dataset on
  /// every selection move, the app state on every panel drag. `datasetTags`
  /// is a cache that only gets a new list instance when captions change, and
  /// the library's identity-plus-length pair catches every way it can be
  /// edited (add and remove mutate it in place; replace and import swap it),
  /// so this bails out without touching the map in the common case.
  void _syncLocalTags() {
    final datasetTags = _dataset.datasetTags;
    final library = _appState.commonTags;
    if (identical(datasetTags, _lastDatasetTags) &&
        identical(library, _lastLibraryTags) &&
        library.length == _lastLibraryLength) {
      return;
    }
    _lastDatasetTags = datasetTags;
    _lastLibraryTags = library;
    _lastLibraryLength = library.length;
    _appState.tagDictionary.setLocalTags(
      datasetUsage: {for (final tag in datasetTags) tag.tag: tag.count},
      libraryTags: library,
    );
  }

  /// Keep the old type active until the new index AND its editor are ready.
  /// A scan can take long enough for another edit to arrive after the first
  /// flush. load/unload flush again before replacing the old session.
  Future<bool> _prepareCaptionType(CaptionType next) async {
    final request = ++_captionRequest;
    bool requested() => mounted && request == _captionRequest;
    if (!await _session.flush() || !requested()) return false;
    final directory = _appState.browsingDirectory ?? _dataset.rootPath;
    if (directory == null) return true;
    final committed = await _dataset.scan(
      directoryPath: directory,
      recursive: _appState.includeSubdirectories,
      captionExtension: next.extension,
      captionFormat: next.format,
      beforeCommit: (selected) {
        final generation = _dataset.generation;
        bool current() => requested() && _dataset.generation == generation;
        if (!requested()) return Future.value(false);
        return selected == null
            ? _session.unload(isCurrent: current)
            : _session.load(
                selected,
                next.extension,
                format: next.format,
                isCurrent: current,
              );
      },
    );
    if (!mounted || !committed) return false;
    // A format-only switch rereads the same file. Its staged row may
    // predate the final flush performed by load().
    final selected = _dataset.selectedPath;
    if (selected != null &&
        _session.image?.path == selected &&
        _session.saveState == SaveState.clean) {
      _dataset.updateCaptionText(selected, _session.captionController.text);
    }
    return true;
  }

  Future<void> _scan(String directory) async {
    final appState = context.read<AppState>();
    // Pending edits belong to the caption file the editor loaded; write them
    // out before the scan re-reads the disk (and possibly switches type).
    if (!await _session.flush() || !mounted) return;
    final committed = await _dataset.scan(
      directoryPath: directory,
      recursive: appState.includeSubdirectories,
      captionExtension: appState.captionExtension,
      captionFormat: appState.captionFormat,
    );
    if (!mounted || !committed) return;
    // The selected path usually survives a rescan, so [_onDatasetChanged]
    // alone would keep showing the previous type's caption; reload
    // explicitly with the extension the scan just indexed.
    final selected = _dataset.selectedFile;
    if (selected != null) {
      _lastLoadedPath = selected.path;
      await _session.load(
        selected,
        _dataset.captionExtension,
        format: _dataset.captionFormat,
      );
    }
  }

  /// A batch rewrite may have replaced the caption of the open image; reload
  /// it so the editor shows the on-disk state.
  void _reloadSessionIfTouched(Set<String> imagePaths) {
    if (!mounted) return;
    final selected = _dataset.selectedFile;
    if (selected == null || !imagePaths.contains(selected.path)) return;
    _session.load(
      selected,
      _dataset.captionExtension,
      format: _dataset.captionFormat,
    );
  }

  Future<void> _openFolder() async {
    // pickDirectory() returns a Uri; on the desktop platforms this app targets
    // it is always a file:// URI wrapping the native path. It is built with
    // Uri.directory, so toFilePath() hands back a trailing separator that
    // getDirectoryPath() never produced — normalize it away. The root string is
    // persisted and compared verbatim (image-operation journals reject a root
    // that differs by even that separator), so it must keep its old shape.
    final directoryUri = await FilePicker.pickDirectory();
    if (directoryUri == null || !mounted) return;
    final directory = p.normalize(directoryUri.toFilePath());
    await _stopDatasetOperations();
    if (!mounted || !await _session.flush() || !mounted) return;
    _clearDatasetTools();
    await _appState.setBrowsingDirectory(directory);
    await _scan(directory);
  }

  Future<bool> _closeForReset() async {
    _captionRequest++;
    await _stopDatasetOperations();
    if (!mounted || !await _session.unload(resetFormat: true) || !mounted) {
      return false;
    }
    _lastLoadedPath = null;
    _editorScope = null;
    _dataset.clear();
    _clearDatasetTools();
    return true;
  }

  Future<void> _stopDatasetOperations() async {
    // The tag filter and the undo history both reference the previous
    // dataset's contents; a running batch would keep writing into it. The
    // agent conversation is likewise about the old dataset.
    _imageOperations.cancel();
    _batchTag.requestCancel();
    await _agentChat.stopAndWait();
    await Future.wait([
      _imageOperations.whenIdle,
      _tagOps.whenIdle,
      _batchTag.whenIdle,
    ]);
  }

  void _clearDatasetTools() {
    _dataset.clearTagFilter();
    // A scope named for the previous dataset's folder would otherwise
    // survive into the new one if both happen to have a folder by that name.
    _dataset.setSubdirectory(null);
    _tagOps.clearHistory();
    _aiTagger.clearResults();
    _imageOperations.clearPlans();
    _agentChat.resetSession(datasetSwitched: true);
  }

  Future<void> _refresh() async {
    final directory = context.read<AppState>().browsingDirectory;
    if (directory != null) {
      await _scan(directory);
    }
  }

  Future<void> _openExternalPreview([File? file]) async {
    final target = file ?? _dataset.selectedFile;
    if (target == null) return;
    final visible = _dataset.visibleFiles;
    var index = visible.indexWhere((f) => f.path == target.path);
    if (index < 0) index = 0;
    await _previewWindow.show(visible.map((f) => f.path).toList(), index);
  }

  /// Clamps a panel width to its own bounds and to whatever room the window
  /// leaves after the other panel and the center minimum.
  double _clampPanelWidth(double value, double otherPanel, double total) {
    final available = total - otherPanel - _centerMinWidth - 2 * _handleWidth;
    final max = available < _panelMinWidth
        ? _panelMinWidth
        : available.clamp(_panelMinWidth, _panelMaxWidth).toDouble();
    return value.clamp(_panelMinWidth, max).toDouble();
  }

  void _persistPanelWidths() {
    context.read<AppState>().updatePanelWidths(
      _leftWidth.value,
      _rightWidth.value,
    );
  }

  /// Clamps the preview pane's height so both center panes stay usable; on
  /// very short windows the panes just share what's there.
  double _clampTopHeight(double value, double total) {
    final max = total - _captionMinHeight - _handleWidth;
    if (max <= _previewMinHeight) {
      return value.clamp(0, max < 0 ? 0 : max).toDouble();
    }
    return value.clamp(_previewMinHeight, max).toDouble();
  }

  void _persistCenterSplit() {
    context.read<AppState>().updateCenterSplit(_centerSplit.value);
  }

  void _toggleAgentPanel() {
    setState(() => _agentOpen = !_agentOpen);
    _appState.settingsService.saveAgentPanelOpen(_agentOpen);
  }

  // Workbench shortcuts, dispatched from the root Focus node instead of a
  // CallbackShortcuts widget: unmatched keys keep bubbling up to the
  // app-level text-editing shortcuts instead of being swallowed here.
  //
  // Global bindings stay active while typing; the rest would conflict with
  // text editing (caret movement, the text field's own undo) and only fire
  // when focus is outside any text field.
  /// Ctrl+F: reveal the library tab first — with the dataset tab in front
  /// the filter field is not mounted (inactive tabs build empty), so its
  /// focus node has nothing to attach to until the tab switches. The
  /// requestFocus is remembered by the node and lands once the field mounts.
  void _focusLibraryFilter() {
    _layout.showInspectorTab(InspectorTab.library);
    _libraryFilterFocus.requestFocus();
  }

  late final Map<SingleActivator, VoidCallback> _globalShortcuts = {
    primaryShortcut(LogicalKeyboardKey.keyS): _session.save,
    primaryShortcut(LogicalKeyboardKey.keyF): _focusLibraryFilter,
    primaryShortcut(LogicalKeyboardKey.keyE): () =>
        _shortcutRelay.runAiForCurrentImage?.call(),
    // Global, not text-guarded: the question "what does this tag mean" comes
    // up mid-caption, with the cursor in the editor.
    primaryShortcut(LogicalKeyboardKey.keyD): _openDictionary,
    // Same reasoning as the dictionary binding: asking the assistant a
    // question mid-caption shouldn't require reaching for the mouse.
    primaryShortcut(LogicalKeyboardKey.keyI): _toggleAgentPanel,
  };

  /// Opens the dictionary window.
  ///
  /// The scope is handed over explicitly: this State's context sits above the
  /// [MultiProvider] that `build` installs, so the dialog could not read the
  /// dataset off it and would lose the per-image filter and the usage bar.
  void _openDictionary() {
    showTagDictionaryDialog(
      context,
      scope: tagDictionaryScope(dataset: _dataset),
    );
  }

  late final Map<SingleActivator, VoidCallback> _nonTextShortcuts = {
    const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
        _dataset.selectByOffset(-1),
    const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
        _dataset.selectByOffset(1),
    // Insertion anchor: step it across the tag list (and the append-at-end
    // state) without reaching for the mouse.
    const SingleActivator(LogicalKeyboardKey.bracketLeft): () =>
        _session.moveAnchor(-1),
    const SingleActivator(LogicalKeyboardKey.bracketRight): () =>
        _session.moveAnchor(1),
    primaryShortcut(LogicalKeyboardKey.keyZ): _undo,
    primaryShortcut(LogicalKeyboardKey.keyZ, shift: true): _redo,
    primaryShortcut(LogicalKeyboardKey.keyY): _redo,
  };

  void _undo() {
    if (_tagOps.canUndo) _replay(_tagOps.undo());
  }

  void _redo() {
    if (_tagOps.canRedo) _replay(_tagOps.redo());
  }

  /// Undo/redo write files, and a file that refuses to be written would
  /// otherwise leave the dataset half-reverted in silence.
  Future<void> _replay(Future<ReplayResult> pending) async {
    final result = await pending;
    if (!mounted || result.failed == 0) return;
    final l10n = AppLocalizations.of(context)!;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.outsideScope
              ? l10n.historyOutsideScope
              : result.conflicts > 0
              ? l10n.undoConflictHint
              : l10n.undoFailedRetryHint(result.failed),
        ),
      ),
    );
  }

  // The four panels as stable instances: every constructor argument is a
  // field or a method tear-off of this State, so one instance serves the
  // whole life of the workbench. Handing the *same* widget to a rebuilt
  // parent lets the framework skip the panel's subtree entirely — which is
  // what makes the splitter ListenableBuilder below cheap to rerun.
  late final AssetsPanel _assetsPanel = AssetsPanel(
    onOpenFolder: _openFolder,
    onRefresh: _refresh,
    onOpenExternalPreview: _openExternalPreview,
  );
  late final PreviewPanel _previewPanel = PreviewPanel(
    onOpenExternalPreview: _openExternalPreview,
  );
  late final CaptionPanel _captionPanel = CaptionPanel(
    shortcutRelay: _shortcutRelay,
  );
  late final TagLibraryPanel _tagLibraryPanel = TagLibraryPanel(
    filterFocusNode: _libraryFilterFocus,
  );

  /// Everything the splitter Row depends on: column visibility and the three
  /// drag-adjusted dimensions.
  late final Listenable _splitterListenable = Listenable.merge([
    _layout,
    _leftWidth,
    _rightWidth,
    _centerSplit,
  ]);

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (_imageOperations.busy) return KeyEventResult.ignored;
    for (final entry in _globalShortcuts.entries) {
      if (entry.key.accepts(event, HardwareKeyboard.instance)) {
        entry.value();
        return KeyEventResult.handled;
      }
    }
    final inTextField =
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorStateOfType<EditableTextState>() !=
        null;
    if (!inTextField) {
      for (final entry in _nonTextShortcuts.entries) {
        if (entry.key.accepts(event, HardwareKeyboard.instance)) {
          entry.value();
          return KeyEventResult.handled;
        }
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    // Keep the session's autosave behavior in sync with the setting. select
    // (not watch): a full watch would rebuild the whole workbench on every
    // AppState notification, including each tag-library edit.
    _session.autoSaveEnabled = context.select<AppState, bool>(
      (s) => s.autoSave,
    );

    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _dataset),
        ChangeNotifierProvider.value(value: _session),
        ChangeNotifierProvider.value(value: _aiTagger),
        ChangeNotifierProvider.value(value: _batchTag),
        ChangeNotifierProvider.value(value: _tagOps),
        ChangeNotifierProvider.value(value: _agentChat),
        ChangeNotifierProvider.value(value: _layout),
      ],
      child: Focus(
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: Column(
          children: [
            WorkbenchTopBar(
              onOpenFolder: _openFolder,
              agentOpen: _agentOpen,
              onToggleAgent: _toggleAgentPanel,
              onUndo: _undo,
              onRedo: _redo,
            ),
            Expanded(
              // The assistant floats over this area, so it is a Stack rather
              // than another column.
              //
              // The BackdropGroup lets the glass surfaces living here, the
              // canvas control bar and the assistant dock, blur from one
              // shared snapshot of this subtree instead of each reading the
              // render target back on its own (see GlassSurface). Dialogs are
              // routes above the Navigator, so they stay outside the group.
              child: LayoutBuilder(
                builder: (context, area) => BackdropGroup(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ListenableBuilder(
                          listenable: _imageOperations,
                          builder: (_, child) => AbsorbPointer(
                            absorbing: _imageOperations.busy,
                            child: ExcludeFocus(
                              excluding: _imageOperations.busy,
                              child: child!,
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const IconNavRail(),
                              Expanded(
                                // The rail sits outside the inner LayoutBuilder so
                                // `total` is already the width the resizable
                                // columns get to share.
                                child: ListenableBuilder(
                                  listenable: _splitterListenable,
                                  builder: (context, _) => LayoutBuilder(
                                    builder: (context, constraints) {
                                      final total = constraints.maxWidth;
                                      final showNavigator =
                                          _layout.navigatorVisible;
                                      final showInspector =
                                          _layout.inspectorVisible;
                                      // A hidden column contributes nothing to the other's clamp.
                                      final left = showNavigator
                                          ? _clampPanelWidth(
                                              _leftWidth.value,
                                              showInspector
                                                  ? _rightWidth.value
                                                  : 0,
                                              total,
                                            )
                                          : 0.0;
                                      final right = showInspector
                                          ? _clampPanelWidth(
                                              _rightWidth.value,
                                              left,
                                              total,
                                            )
                                          : 0.0;
                                      return Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (showNavigator) ...[
                                            SizedBox(
                                              width: left,
                                              child: _assetsPanel,
                                            ),
                                            ResizeHandle(
                                              onDragStart: (x) {
                                                _dragAnchorX = x;
                                                _dragStartWidth = left;
                                              },
                                              onDragUpdate: (x) {
                                                _leftWidth.value =
                                                    _clampPanelWidth(
                                                      _dragStartWidth +
                                                          (x - _dragAnchorX),
                                                      right,
                                                      total,
                                                    );
                                              },
                                              onDragEnd: _persistPanelWidths,
                                              onReset: () {
                                                _leftWidth.value =
                                                    SettingsService
                                                        .defaultLeftPanelWidth;
                                                _persistPanelWidths();
                                              },
                                            ),
                                          ],
                                          Expanded(
                                            child: LayoutBuilder(
                                              builder: (context, center) {
                                                final totalHeight =
                                                    center.maxHeight;
                                                final topHeight =
                                                    _clampTopHeight(
                                                      _centerSplit.value *
                                                          totalHeight,
                                                      totalHeight,
                                                    );
                                                return Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                    SizedBox(
                                                      height: topHeight,
                                                      // No padding: the canvas *is* the
                                                      // window background, and the image
                                                      // carries its own radius + shadow.
                                                      child: _previewPanel,
                                                    ),
                                                    ResizeHandle(
                                                      axis: Axis.vertical,
                                                      onDragStart: (y) {
                                                        _dragAnchorY = y;
                                                        _dragStartTopHeight =
                                                            topHeight;
                                                      },
                                                      onDragUpdate: (y) {
                                                        _centerSplit.value =
                                                            _clampTopHeight(
                                                              _dragStartTopHeight +
                                                                  (y -
                                                                      _dragAnchorY),
                                                              totalHeight,
                                                            ) /
                                                            totalHeight;
                                                      },
                                                      onDragEnd:
                                                          _persistCenterSplit,
                                                      onReset: () {
                                                        _centerSplit.value =
                                                            SettingsService
                                                                .defaultCenterSplit;
                                                        _persistCenterSplit();
                                                      },
                                                    ),
                                                    Expanded(
                                                      // Flush like the canvas: the editor
                                                      // is a panel, and its own top
                                                      // hairline is the only separator.
                                                      child: _captionPanel,
                                                    ),
                                                  ],
                                                );
                                              },
                                            ),
                                          ),
                                          if (showInspector) ...[
                                            ResizeHandle(
                                              onDragStart: (x) {
                                                _dragAnchorX = x;
                                                _dragStartWidth = right;
                                              },
                                              onDragUpdate: (x) {
                                                _rightWidth.value =
                                                    _clampPanelWidth(
                                                      _dragStartWidth -
                                                          (x - _dragAnchorX),
                                                      left,
                                                      total,
                                                    );
                                              },
                                              onDragEnd: _persistPanelWidths,
                                              onReset: () {
                                                _rightWidth.value =
                                                    SettingsService
                                                        .defaultRightPanelWidth;
                                                _persistPanelWidths();
                                              },
                                            ),
                                            SizedBox(
                                              width: right,
                                              child: _tagLibraryPanel,
                                            ),
                                          ],
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_agentOpen)
                        AgentDock(
                          area: area.biggest,
                          onClose: _toggleAgentPanel,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const StatusBar(),
          ],
        ),
      ),
    );
  }
}
