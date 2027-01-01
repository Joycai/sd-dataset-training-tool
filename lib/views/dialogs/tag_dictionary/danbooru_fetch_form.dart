import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/tag_dictionary.dart';
import '../../../services/danbooru_api.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/panel_widgets.dart';
import 'dictionary_controls.dart';

/// Look a tag up on danbooru and decide, from the answer, whether to write it
/// into the dictionary.
///
/// The order matters: the previous flow asked for a name, wrote nothing, and
/// left the result to be discovered in the editor. Here the result is the
/// point — category, post count, wiki excerpt and exactly which fields a write
/// would touch, before anything is written.
class DanbooruFetchForm extends StatefulWidget {
  const DanbooruFetchForm({
    super.key,
    required this.initial,
    required this.fetching,
    required this.onCancel,
    required this.onLookup,
    required this.isKnownLocally,
    required this.onWrite,
    required this.onOpen,
  });

  final String initial;
  final bool fetching;
  final VoidCallback onCancel;
  final Future<DanbooruTagInfo?> Function(String query) onLookup;

  /// Whether this dictionary already has the tag; decides whether the primary
  /// action writes it or simply goes to it.
  final bool Function(String name) isKnownLocally;

  final Future<void> Function(DanbooruTagInfo info) onWrite;
  final ValueChanged<String> onOpen;

  @override
  State<DanbooruFetchForm> createState() => _FetchFormState();
}

class _FetchFormState extends State<DanbooruFetchForm> {
  late final TextEditingController _query = TextEditingController(
    text: widget.initial,
  );
  DanbooruTagInfo? _result;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final value = _query.text.trim();
    if (value.isEmpty) return;
    final info = await widget.onLookup(value);
    if (mounted) setState(() => _result = info);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final result = _result;
    final known = result != null && widget.isKnownLocally(result.name);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                l10n.dictFetchAction,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  l10n.dictFetchPrivacyNote,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: AppText.micro,
                    color: semantic.muted,
                  ),
                ),
              ),
              PanelIconButton(
                icon: Icons.close,
                tooltip: l10n.cancel,
                size: 15,
                onPressed: widget.onCancel,
              ),
            ],
          ),
          const SizedBox(height: 12),
          dictionaryFieldLabel(l10n.dictFetchPromptLabel, semantic),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _query,
                  autofocus: true,
                  style: monoStyle(context, size: AppText.secondary),
                  decoration: InputDecoration(
                    hintText: l10n.dictFetchPromptHint,
                    isDense: true,
                  ),
                  onSubmitted: (_) => _run(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: widget.fetching ? null : _run,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 34),
                ),
                child: widget.fetching
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 1.5),
                      )
                    : Text(
                        l10n.dictFetchLookupAction,
                        style: const TextStyle(fontSize: AppText.secondary),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l10n.dictFetchPromptNote,
            style: TextStyle(fontSize: AppText.micro, color: semantic.muted),
          ),
          if (result != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border.all(color: semantic.line),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          result.name,
                          overflow: TextOverflow.ellipsis,
                          style: monoStyle(context, size: AppText.base),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Icon(
                        result.knownToDanbooru
                            ? Icons.check_circle_outline
                            : Icons.help_outline,
                        size: 12,
                        color: result.knownToDanbooru
                            ? semantic.ok
                            : semantic.warn,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          result.knownToDanbooru
                              ? l10n.dictFetchedHeader(
                                  dictionaryCategoryLabel(
                                    l10n,
                                    result.category ?? TagCategory.general,
                                  ),
                                  result.postCount,
                                )
                              : l10n.dictFetchUnknown(result.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppText.micro,
                            color: semantic.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (result.wikiExcerpt case final excerpt?) ...[
                    const SizedBox(height: 8),
                    Text(
                      excerpt,
                      style: TextStyle(
                        fontSize: AppText.micro,
                        color: scheme.onSurface,
                        height: 1.45,
                      ),
                    ),
                  ],
                  if (result.knownToDanbooru && !known) ...[
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          l10n.dictFetchWillWrite,
                          style: TextStyle(
                            fontSize: AppText.micro,
                            color: semantic.muted,
                          ),
                        ),
                        for (final field in [
                          l10n.dictAddTagCategoryLabel,
                          l10n.dictFetchFieldPostCount,
                          l10n.dictAliasesLabel,
                        ])
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: semantic.raised,
                              border: Border.all(color: semantic.line),
                              borderRadius: BorderRadius.circular(
                                AppRadii.input,
                              ),
                            ),
                            child: Text(
                              field,
                              style: const TextStyle(fontSize: AppText.micro),
                            ),
                          ),
                        Text(
                          l10n.dictFetchKeepsEdits,
                          style: TextStyle(
                            fontSize: AppText.micro,
                            color: semantic.muted.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (known) ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n.dictFetchAlreadyKnown,
                      style: TextStyle(
                        fontSize: AppText.micro,
                        color: semantic.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Spacer(),
                TextButton(
                  onPressed: widget.onCancel,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    l10n.cancel,
                    style: const TextStyle(fontSize: AppText.secondary),
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: !result.knownToDanbooru
                      ? null
                      : known
                      ? () => widget.onOpen(result.name)
                      : () => widget.onWrite(result),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 30),
                  ),
                  child: Text(
                    known
                        ? l10n.dictFetchOpenAction
                        : l10n.dictFetchWriteAction,
                    style: const TextStyle(fontSize: AppText.secondary),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
