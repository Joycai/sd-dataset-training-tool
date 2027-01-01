import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/llm_models.dart';
import '../../../models/tag_dictionary.dart';
import '../../../models/tag_translation.dart';
import '../../../services/danbooru_api.dart';
import '../../../services/external_url_opener.dart';
import '../../../services/llm/llm_client.dart';
import '../../../services/tag_ai_translate.dart';
import '../../../state/app_state.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/external_links.dart';
import 'dictionary_controls.dart';

/// The editor for one tag: its translation, its note, and the actions that
/// only make sense for the kind of tag it is.
class TranslationForm extends StatefulWidget {
  const TranslationForm({
    super.key,
    required this.tag,
    required this.entry,
    required this.dictionaryEntry,
    required this.custom,
    required this.info,
    required this.fetching,
    required this.datasetUsage,
    required this.datasetImages,
    required this.glossaryLanguage,
    required this.onSave,
    required this.onFetch,
    required this.onDeleteTranslation,
    required this.onRemoveCustom,
    required this.onAddFromDanbooru,
  });

  final String tag;
  final TagTranslation? entry;
  final TagDictionaryEntry? dictionaryEntry;
  final bool custom;

  /// What danbooru said about this tag, once it has been looked up.
  final DanbooruTagInfo? info;

  final bool fetching;

  /// Images in the open dataset carrying this tag, and the size of the dataset
  /// they are a share of. Null / zero when there is no dataset behind this.
  final int? datasetUsage;
  final int datasetImages;

  /// Which glossary the save writes into; the AI prompt needs it.
  final String glossaryLanguage;

  final Future<void> Function(
    String text,
    String? note,
    TagTranslationSource source,
  )
  onSave;
  final Future<void> Function() onFetch;

  /// Both confirm before they act. The host owns the two stores.
  final Future<void> Function() onDeleteTranslation;
  final Future<void> Function() onRemoveCustom;

  /// Null when there is nothing to add — the dictionary already has the tag.
  final Future<void> Function(DanbooruTagInfo info)? onAddFromDanbooru;

  @override
  State<TranslationForm> createState() => _TranslationFormState();
}

class _TranslationFormState extends State<TranslationForm> {
  late final TextEditingController _text = TextEditingController(
    text: widget.entry?.text ?? '',
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.entry?.note ?? '',
  );
  bool _dirty = false;
  bool _translating = false;
  // The same form survives a save or a dictionary refresh. A late AI
  // reply must still belong to the translation the user asked about.
  int _translationRevision = 0;

  /// Provenance for the next save. Set to [TagTranslationSource.danbooru] only
  /// while the field holds text taken verbatim from danbooru; typing over it
  /// makes it the user's own again, so the "clear AI/danbooru translations"
  /// escape hatch never throws away something hand-edited.
  TagTranslationSource _source = TagTranslationSource.manual;

  @override
  void didUpdateWidget(TranslationForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.entry;
    final current = widget.entry;
    if (identical(previous, current)) return;
    if (previous?.text != current?.text) _translationRevision++;

    // A lookup can persist a wiki note while either field has a draft.
    // Merge the clean fields independently, keeping dirty text and selection.
    void refresh(TextEditingController field, String? saved, String? next) {
      if (field.text == (saved ?? '') && field.text != (next ?? '')) {
        field.text = next ?? '';
      }
    }

    refresh(_text, previous?.text, current?.text);
    refresh(_note, previous?.note, current?.note);
    _dirty =
        _text.text != (current?.text ?? '') ||
        _note.text != (current?.note ?? '');
    if (!_dirty) _source = TagTranslationSource.manual;
  }

  @override
  void dispose() {
    _text.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    _translationRevision++;
    final text = _text.text;
    final note = _note.text;
    await widget.onSave(text, note, _source);
    if (mounted && text == _text.text && note == _note.text) {
      setState(() => _dirty = false);
    }
  }

  /// Back to what is on disk. The counterpart to a field that saves on Enter:
  /// without it, a half-typed replacement can only be undone by remembering
  /// the original.
  void _revert() {
    _translationRevision++;
    _text.text = widget.entry?.text ?? '';
    _note.text = widget.entry?.note ?? '';
    setState(() {
      _dirty = false;
      _source = widget.entry?.source ?? TagTranslationSource.manual;
    });
  }

  void _useAsTranslation(String value) {
    _translationRevision++;
    _text.text = value;
    setState(() {
      _dirty = true;
      _source = TagTranslationSource.danbooru;
    });
  }

  void _useAsNote(String value) {
    _note.text = value;
    setState(() => _dirty = true);
  }

  /// Asks the configured backend for a gloss. Fills the field and marks the
  /// entry as the assistant's — never saves on the user's behalf, so a wrong
  /// answer costs one glance and no cleanup.
  Future<void> _aiTranslate(LlmProviderProfile profile) async {
    final l10n = AppLocalizations.of(context)!;
    final revision = _translationRevision;
    setState(() => _translating = true);
    try {
      final gloss = await translateTagWithLlm(
        profile: profile,
        tag: widget.tag,
        languageCode: widget.glossaryLanguage,
        // Whatever this dialog already knows about the tag: the wiki excerpt
        // is what turns a guess at an opaque tag into an answer.
        note: widget.info?.wikiExcerpt ?? _note.text,
      );
      if (!mounted || revision != _translationRevision) return;
      _text.text = gloss;
      setState(() {
        _dirty = true;
        _source = TagTranslationSource.llm;
      });
    } on LlmException catch (e) {
      if (!mounted || revision != _translationRevision) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.dictAiTranslateFailed(e.message))),
      );
    } finally {
      if (mounted) setState(() => _translating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final entry = widget.entry;
    final hit = widget.dictionaryEntry;
    final profile = context.select<AppState, LlmProviderProfile?>(
      (s) => s.activeLlmProfile,
    );
    // The entry's own aliases only. Danbooru's recorded `other_names` render
    // in the danbooru block below instead — showing them here too would put
    // the same chips on screen twice.
    final aliases = hit?.aliases ?? const <String>[];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, pane) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(widget.tag, style: monoStyle(context, size: 16)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: dictionaryCategoryColor(
                                context,
                                hit?.category,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              hit == null
                                  ? l10n.dictOrphanBadge
                                  : l10n.dictCategoryAndCount(
                                      dictionaryCategoryLabel(
                                        l10n,
                                        hit.category,
                                      ),
                                      hit.postCount,
                                    ),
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
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Non-flex, so the actions keep the right edge; the tag
                // column beside them is the tight Expanded that absorbs the
                // slack. The inner Wrap still bounds them, because two
                // localized labels can be wider than a narrow pane.
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: pane.maxWidth * 0.62),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      // Offered on hand-added tags too: a collected dataset
                      // tag is usually a real danbooru tag, and one danbooru
                      // has never heard of gets its "not on danbooru" mark —
                      // exactly what tells the batch update to skip it.
                      DictionaryMiniAction(
                        icon: Icons.cloud_sync_outlined,
                        label: widget.fetching
                            ? l10n.dictFetching
                            : l10n.dictDanbooruUpdateAction,
                        busy: widget.fetching,
                        onTap: widget.fetching ? null : widget.onFetch,
                      ),
                      // No wiki link for a tag known to be the user's own
                      // invention — the page cannot exist.
                      if (!widget.custom ||
                          widget.info?.knownToDanbooru == true)
                        DictionaryMiniAction(
                          icon: Icons.menu_book_outlined,
                          label: l10n.tagWikiAction,
                          onTap: () =>
                              openExternalUrl(danbooruWikiUrl(widget.tag)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (aliases.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  l10n.dictAliasesLabel,
                  style: TextStyle(
                    fontSize: AppText.micro,
                    color: semantic.muted,
                  ),
                ),
                for (final alias in aliases.take(8))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      border: Border.all(color: semantic.line),
                      borderRadius: BorderRadius.circular(AppRadii.input),
                    ),
                    child: Text(
                      alias,
                      style: monoStyle(context, size: AppText.micro),
                    ),
                  ),
                Text(
                  l10n.dictAliasesHint,
                  style: TextStyle(
                    fontSize: AppText.micro,
                    color: semantic.muted.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: dictionaryFieldLabel(
                  l10n.dictTranslationLabel,
                  semantic,
                ),
              ),
              // Offered only when there is a backend to ask. A button whose
              // only outcome is "configure a backend first" is a dead end.
              if (profile != null)
                DictionaryMiniAction(
                  icon: Icons.auto_awesome_outlined,
                  label: _translating
                      ? l10n.dictAiTranslating
                      : l10n.dictAiTranslateAction,
                  accent: true,
                  busy: _translating,
                  onTap: _translating ? null : () => _aiTranslate(profile),
                ),
            ],
          ),
          const SizedBox(height: 5),
          TextField(
            controller: _text,
            autofocus: true,
            style: const TextStyle(fontSize: AppText.secondary),
            decoration: InputDecoration(
              hintText: l10n.dictTranslationHint,
              isDense: true,
            ),
            // Every keystroke, not only the first: the save button now also
            // watches whether the field is empty.
            onChanged: (_) => setState(() {
              _translationRevision++;
              _dirty = true;
              // Typing over danbooru's or the model's own wording makes the
              // entry the user's again, so a later "clear fetched translations"
              // leaves it alone.
              _source = TagTranslationSource.manual;
            }),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 5),
          Text(
            l10n.dictDeleteHint,
            style: TextStyle(fontSize: AppText.micro, color: semantic.muted),
          ),
          const SizedBox(height: 12),
          dictionaryFieldLabel(l10n.dictNoteLabel, semantic),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 4,
            style: const TextStyle(fontSize: AppText.secondary),
            decoration: InputDecoration(
              hintText: l10n.dictNoteHint,
              isDense: true,
            ),
            onChanged: (_) {
              if (!_dirty) setState(() => _dirty = true);
            },
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              // One Expanded holding the whole provenance line, so the two
              // buttons stay pinned to the right edge instead of drifting as
              // that line grows and shrinks. The Spacer this replaces was one
              // flex child among three, which handed it a third of the slack
              // and moved the buttons on every rebuild.
              Expanded(
                child: Row(
                  children: [
                    if (entry != null) ...[
                      Flexible(
                        child: DictionaryBadge(
                          label: _sourceLabel(l10n, entry.source),
                          color: entry.source == TagTranslationSource.manual
                              ? semantic.muted
                              : scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_dirty && _source != entry.source)
                        Flexible(
                          child: Text(
                            l10n.dictSourceBecomes(_sourceLabel(l10n, _source)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppText.micro,
                              color: semantic.muted,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: _dirty ? _revert : null,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  l10n.dictRevertAction,
                  style: const TextStyle(fontSize: AppText.secondary),
                ),
              ),
              const SizedBox(width: 6),
              FilledButton(
                // An empty field no longer means "delete"; with nothing to
                // write, saving would be a no-op that looks like a success.
                onPressed: _dirty && _text.text.trim().isNotEmpty
                    ? _save
                    : null,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 30),
                ),
                child: Text(
                  l10n.save,
                  style: const TextStyle(fontSize: AppText.secondary),
                ),
              ),
            ],
          ),
          if (entry != null || widget.custom) ...[
            const SizedBox(height: 14),
            Container(height: 1, color: semantic.line),
            const SizedBox(height: 10),
            // Two separate questions, so two separate buttons: a translation
            // can be wrong for a tag that still belongs in the dictionary, and
            // a hand-added tag can be a mistake while its translation was fine.
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (entry != null)
                  OutlinedButton.icon(
                    onPressed: widget.onDeleteTranslation,
                    icon: const Icon(Icons.translate, size: 14),
                    label: Text(
                      l10n.dictDeleteTranslationAction,
                      style: const TextStyle(fontSize: AppText.secondary),
                    ),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: scheme.error,
                    ),
                  ),
                if (widget.custom)
                  OutlinedButton.icon(
                    onPressed: widget.onRemoveCustom,
                    icon: const Icon(Icons.delete_outline, size: 14),
                    label: Text(
                      l10n.dictRemoveCustomAction,
                      style: const TextStyle(fontSize: AppText.secondary),
                    ),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: scheme.error,
                    ),
                  ),
              ],
            ),
          ],
          if (widget.info case final info?) ...[
            const SizedBox(height: 14),
            _danbooruSection(l10n, semantic, info),
          ],
          if (widget.datasetUsage case final uses?
              when widget.datasetImages > 0)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _UsageBar(uses: uses, total: widget.datasetImages),
            ),
        ],
      ),
    );
  }

  /// What the lookup came back with. Everything here is a *candidate* — one
  /// click to adopt, never written on the user's behalf. Danbooru's
  /// `other_names` are given translations rather than guesses, but which of
  /// them is the right gloss (and whether it is in the right language at all)
  /// is a judgment only the user can make.
  Widget _danbooruSection(
    AppLocalizations l10n,
    AppSemanticColors semantic,
    DanbooruTagInfo info,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: semantic.raised,
        border: Border.all(color: semantic.line),
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.cloud_done_outlined, size: 13, color: semantic.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  info.knownToDanbooru
                      ? l10n.dictFetchedHeader(
                          dictionaryCategoryLabel(
                            l10n,
                            info.category ?? TagCategory.general,
                          ),
                          info.postCount,
                        )
                      : l10n.dictFetchUnknown(info.name),
                  style: TextStyle(
                    fontSize: AppText.micro,
                    color: semantic.muted,
                  ),
                ),
              ),
            ],
          ),
          // A tag danbooru has but this dictionary does not: adding it is what
          // turns the lookup into a tag the completion list can offer.
          if (info.knownToDanbooru && widget.onAddFromDanbooru != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => widget.onAddFromDanbooru!(info),
                icon: const Icon(Icons.library_add_outlined, size: 14),
                label: Text(
                  l10n.dictFetchAddAction,
                  style: const TextStyle(fontSize: AppText.secondary),
                ),
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ],
          if (info.otherNames.isNotEmpty) ...[
            const SizedBox(height: 10),
            dictionaryFieldLabel(l10n.dictFetchOtherNames, semantic),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final name in info.otherNames)
                  _CandidateChip(
                    label: name,
                    onTap: () => _useAsTranslation(name),
                  ),
              ],
            ),
          ],
          if (info.wikiExcerpt case final excerpt?) ...[
            const SizedBox(height: 10),
            dictionaryFieldLabel(l10n.dictFetchWikiLabel, semantic),
            Text(
              excerpt,
              style: TextStyle(
                fontSize: AppText.micro,
                color: scheme.onSurface,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _useAsNote(excerpt),
                icon: const Icon(Icons.subject, size: 14),
                label: Text(
                  l10n.dictFetchUseAsNote,
                  style: const TextStyle(fontSize: AppText.secondary),
                ),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
              ),
            ),
          ] else if (info.knownToDanbooru) ...[
            const SizedBox(height: 8),
            Text(
              l10n.dictFetchNoWiki,
              style: TextStyle(fontSize: AppText.micro, color: semantic.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// How much of the open dataset carries this tag. The number that decides
/// whether a translation is worth writing at all.
class _UsageBar extends StatelessWidget {
  const _UsageBar({required this.uses, required this.total});

  final int uses;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    final fraction = total == 0 ? 0.0 : (uses / total).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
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
              Text(
                l10n.dictUsageLabel,
                style: TextStyle(
                  fontSize: AppText.micro,
                  color: semantic.muted,
                ),
              ),
              const Spacer(),
              Text(
                l10n.dictUsageValue(uses, (fraction * 100).round()),
                style: TextStyle(
                  fontSize: AppText.micro,
                  color: semantic.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 3,
              backgroundColor: semantic.line,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// A one-click translation candidate from danbooru's `other_names`.
class _CandidateChip extends StatelessWidget {
  const _CandidateChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: AppLocalizations.of(context)!.dictFetchUseAsTranslation,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: semantic.panel,
              border: Border.all(color: scheme.primary.withValues(alpha: 0.45)),
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: Text(
              label,
              style: const TextStyle(fontSize: AppText.secondary),
            ),
          ),
        ),
      ),
    );
  }
}

String _sourceLabel(AppLocalizations l10n, TagTranslationSource source) =>
    switch (source) {
      TagTranslationSource.manual => l10n.dictSourceManual,
      TagTranslationSource.llm => l10n.dictSourceLlm,
      TagTranslationSource.danbooru => l10n.dictSourceDanbooru,
    };
