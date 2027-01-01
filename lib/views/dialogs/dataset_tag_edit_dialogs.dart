import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../state/dataset_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/panel_widgets.dart';

enum DatasetEditMode { replace, insertBefore, insertAfter }

enum _AddPosition { head, tail, at }

Future<(DatasetEditMode, String)?> showDatasetReplaceDialog(
  BuildContext context, {
  required DatasetTag entry,
  required String? scopeLabel,
}) => showDialog<(DatasetEditMode, String)>(
  context: context,
  builder: (_) => _ReplaceDialog(
    tag: entry.tag,
    count: entry.count,
    scopeLabel: scopeLabel,
  ),
);

Future<(String, int?, bool)?> showDatasetAddTagsDialog(
  BuildContext context, {
  required int totalCount,
  required int filteredCount,
  required String? scopeLabel,
}) => showDialog<(String, int?, bool)>(
  context: context,
  builder: (_) => _AddTagsDialog(
    totalCount: totalCount,
    filteredCount: filteredCount,
    scopeLabel: scopeLabel,
  ),
);

/// Mode picker + tag input for the dataset-wide replace / insert operation.
/// Pops `(mode, input)` on apply, null on cancel.
class _ReplaceDialog extends StatefulWidget {
  const _ReplaceDialog({
    required this.tag,
    required this.count,
    this.scopeLabel,
  });

  final String tag;

  /// How many images this sweep will touch — every image already carrying
  /// [tag], which is exactly what [count] already reflects (it comes from
  /// [DatasetState.datasetTags], itself scoped to the active subdirectory).
  final int count;

  /// The active subdirectory's display name, or null for the whole dataset.
  final String? scopeLabel;

  @override
  State<_ReplaceDialog> createState() => _ReplaceDialogState();
}

class _ReplaceDialogState extends State<_ReplaceDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.tag,
  );
  DatasetEditMode _mode = DatasetEditMode.replace;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setMode(DatasetEditMode mode) {
    if (_mode == mode) return;
    setState(() {
      // The prefilled tag only makes sense as a replacement seed; swap it
      // out when moving to insert modes and back.
      if (_mode == DatasetEditMode.replace && _controller.text == widget.tag) {
        _controller.clear();
      } else if (mode == DatasetEditMode.replace && _controller.text.isEmpty) {
        _controller.text = widget.tag;
      }
      _mode = mode;
    });
  }

  void _submit() {
    if (_controller.text.trim().isEmpty) return;
    Navigator.of(context).pop((_mode, _controller.text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final canApply = _controller.text.trim().isNotEmpty;

    return AlertDialog(
      title: Text(l10n.replaceDialogTitle),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: semantic.raised,
                border: Border.all(color: semantic.line),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(widget.tag, style: monoStyle(context, size: 12)),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                FilterChipPill(
                  label: l10n.replaceModeReplace,
                  selected: _mode == DatasetEditMode.replace,
                  onTap: () => _setMode(DatasetEditMode.replace),
                ),
                FilterChipPill(
                  label: l10n.replaceModeBefore,
                  selected: _mode == DatasetEditMode.insertBefore,
                  onTap: () => _setMode(DatasetEditMode.insertBefore),
                ),
                FilterChipPill(
                  label: l10n.replaceModeAfter,
                  selected: _mode == DatasetEditMode.insertAfter,
                  onTap: () => _setMode(DatasetEditMode.insertAfter),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(hintText: l10n.replaceInputHint),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                widget.scopeLabel == null
                    ? l10n.replaceAffectedCount(widget.count)
                    : '${l10n.replaceAffectedCount(widget.count)} · '
                          '${l10n.subdirScopeNotice(widget.scopeLabel!)}',
                style: TextStyle(fontSize: 11.5, color: semantic.muted),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: canApply ? _submit : null,
          child: Text(l10n.applyCountButton(widget.count)),
        ),
      ],
    );
  }
}

/// Tag input + insert position + scope for the "add tags to all images"
/// operation. Pops `(input, index, onlyFiltered)` on apply — index null
/// means append at the end — or null on cancel.
class _AddTagsDialog extends StatefulWidget {
  const _AddTagsDialog({
    required this.totalCount,
    required this.filteredCount,
    this.scopeLabel,
  });

  final int totalCount;
  final int filteredCount;

  /// The active subdirectory's display name, or null for the whole dataset.
  final String? scopeLabel;

  @override
  State<_AddTagsDialog> createState() => _AddTagsDialogState();
}

class _AddTagsDialogState extends State<_AddTagsDialog> {
  final TextEditingController _tagsController = TextEditingController();
  final TextEditingController _indexController = TextEditingController();
  _AddPosition _position = _AddPosition.tail;
  bool _onlyFiltered = false;

  @override
  void dispose() {
    _tagsController.dispose();
    _indexController.dispose();
    super.dispose();
  }

  /// User-facing position is 1-based; null = append at the end.
  int? get _index => switch (_position) {
    _AddPosition.head => 0,
    _AddPosition.tail => null,
    _AddPosition.at => switch (int.tryParse(_indexController.text.trim())) {
      final n? when n >= 1 => n - 1,
      _ => null,
    },
  };

  bool get _canApply {
    if (_tagsController.text.trim().isEmpty) return false;
    if (_position == _AddPosition.at && _index == null) return false;
    return true;
  }

  void _submit() {
    if (!_canApply) return;
    Navigator.of(context).pop((_tagsController.text, _index, _onlyFiltered));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final filtered = widget.filteredCount != widget.totalCount;
    final targetCount = _onlyFiltered
        ? widget.filteredCount
        : widget.totalCount;

    return AlertDialog(
      title: Text(l10n.addTagsGlobalTitle),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _tagsController,
              autofocus: true,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(hintText: l10n.replaceInputHint),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.addTagsPositionLabel,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: semantic.muted,
              ),
            ),
            const SizedBox(height: 7),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChipPill(
                  label: l10n.addTagsPosHead,
                  selected: _position == _AddPosition.head,
                  onTap: () => setState(() => _position = _AddPosition.head),
                ),
                FilterChipPill(
                  label: l10n.addTagsPosTail,
                  selected: _position == _AddPosition.tail,
                  onTap: () => setState(() => _position = _AddPosition.tail),
                ),
                FilterChipPill(
                  label: l10n.addTagsPosIndex,
                  selected: _position == _AddPosition.at,
                  onTap: () => setState(() => _position = _AddPosition.at),
                ),
                if (_position == _AddPosition.at)
                  SizedBox(
                    width: 90,
                    child: TextField(
                      controller: _indexController,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontSize: 13),
                      decoration: InputDecoration(
                        hintText: l10n.addTagsIndexHint,
                        hintStyle: const TextStyle(fontSize: 11.5),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _submit(),
                    ),
                  ),
              ],
            ),
            if (filtered) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 30,
                    height: 26,
                    child: Checkbox(
                      value: _onlyFiltered,
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) =>
                          setState(() => _onlyFiltered = v ?? false),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      l10n.batchTagScopeFiltered(widget.filteredCount),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                widget.scopeLabel == null
                    ? l10n.addTagsGlobalTargetCount(targetCount)
                    : '${l10n.addTagsGlobalTargetCount(targetCount)} · '
                          '${l10n.subdirScopeNotice(widget.scopeLabel!)}',
                style: TextStyle(fontSize: 11.5, color: semantic.muted),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: _canApply ? _submit : null,
          child: Text(l10n.applyCountButton(targetCount)),
        ),
      ],
    );
  }
}
