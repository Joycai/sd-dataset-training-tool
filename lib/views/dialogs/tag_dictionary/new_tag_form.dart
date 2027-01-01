import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/tag_dictionary.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/tag_text.dart';
import '../../../widgets/panel_widgets.dart';
import 'dictionary_controls.dart';

/// Name, category, gloss and aliases for a tag danbooru does not have.
///
/// A pane rather than a dialog: it replaces the tag editor in the same column,
/// so the list of what is already in the dictionary stays visible while a new
/// entry is being written — which is exactly what tells the user whether they
/// need one.
class NewTagForm extends StatefulWidget {
  const NewTagForm({super.key, required this.onCancel, required this.onSubmit});

  final VoidCallback onCancel;

  /// Takes the finished entry plus the translation to write alongside it.
  final Future<void> Function(TagDictionaryEntry entry, String gloss) onSubmit;

  @override
  State<NewTagForm> createState() => _NewTagFormState();
}

class _NewTagFormState extends State<NewTagForm> {
  final _name = TextEditingController();
  final _gloss = TextEditingController();
  final _aliases = TextEditingController();
  TagCategory _category = TagCategory.character;
  bool _autocomplete = true;

  @override
  void dispose() {
    _name.dispose();
    _gloss.dispose();
    _aliases.dispose();
    super.dispose();
  }

  String get _canonical => danbooruTagName(_name.text.trim());

  void _submit() {
    if (_canonical.isEmpty) return;
    widget.onSubmit(
      TagDictionaryEntry(
        name: _canonical,
        category: _category,
        aliases: [
          for (final alias in _aliases.text.split(','))
            if (alias.trim().isNotEmpty) alias.trim(),
        ],
        autocomplete: _autocomplete,
      ),
      _gloss.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final semantic = context.semantic;
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 15, 18, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  l10n.dictNewTagTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  l10n.dictNewTagDesc,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppText.micro,
                    color: semantic.muted,
                  ),
                ),
              ),
              const Spacer(),
              PanelIconButton(
                icon: Icons.close,
                tooltip: l10n.cancel,
                size: 15,
                onPressed: widget.onCancel,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    dictionaryFieldLabel(l10n.dictAddTagNameLabel, semantic),
                    TextField(
                      controller: _name,
                      autofocus: true,
                      style: monoStyle(context, size: AppText.secondary),
                      decoration: InputDecoration(
                        hintText: l10n.dictAddTagNameHint,
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      // The canonical spelling, live: the field accepts what
                      // the user has in hand and this line says what will
                      // actually be stored.
                      _canonical.isEmpty
                          ? l10n.dictNewTagSpellingHint
                          : l10n.dictNewTagSpellingPreview(_canonical),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppText.micro,
                        color: semantic.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 160,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    dictionaryFieldLabel(
                      l10n.dictAddTagCategoryLabel,
                      semantic,
                    ),
                    DropdownButtonFormField<TagCategory>(
                      initialValue: _category,
                      // Without this the button sizes to its widest item and
                      // overflows a fixed-width column the moment a localized
                      // category name is long.
                      isExpanded: true,
                      decoration: const InputDecoration(isDense: true),
                      style: const TextStyle(fontSize: AppText.secondary),
                      items: [
                        for (final category in TagCategory.values)
                          DropdownMenuItem(
                            value: category,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: dictionaryCategoryColor(
                                      context,
                                      category,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                // The menu is 160px wide and a localized
                                // category name can outgrow it.
                                Flexible(
                                  child: Text(
                                    dictionaryCategoryLabel(l10n, category),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      onChanged: (value) => setState(
                        () => _category = value ?? TagCategory.general,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          dictionaryFieldLabel(l10n.dictTranslationLabel, semantic),
          TextField(
            controller: _gloss,
            style: const TextStyle(fontSize: AppText.secondary),
            decoration: InputDecoration(
              hintText: l10n.dictTranslationHint,
              isDense: true,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          dictionaryFieldLabel(l10n.dictNewTagAliasesLabel, semantic),
          TextField(
            controller: _aliases,
            style: monoStyle(context, size: AppText.secondary),
            decoration: InputDecoration(
              hintText: l10n.dictNewTagAliasesHint,
              isDense: true,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border.all(color: semantic.line),
              borderRadius: BorderRadius.circular(AppRadii.control),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.dictNewTagAutocompleteTitle,
                        style: const TextStyle(fontSize: AppText.secondary),
                      ),
                      Text(
                        l10n.dictNewTagAutocompleteDesc,
                        style: TextStyle(
                          fontSize: AppText.micro,
                          color: semantic.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                AppSwitch(
                  value: _autocomplete,
                  onChanged: (value) => setState(() => _autocomplete = value),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.dictNewTagExistsHint,
                  style: TextStyle(
                    fontSize: AppText.micro,
                    color: semantic.muted,
                  ),
                ),
              ),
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
                onPressed: _canonical.isEmpty ? null : _submit,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 30),
                ),
                child: Text(
                  l10n.dictNewTagSubmit,
                  style: const TextStyle(fontSize: AppText.secondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
