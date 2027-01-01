# Split large desktop views and backend responsibilities

Keep the public dialog, panel and HTTP entry points and preserve the P1/P2
fixes in the working tree. Use normal Dart libraries, relative imports and the
existing Provider ownership. Keep I/O in services. No dependency changes.

## Scope and implementation

The baseline below includes the P1 and P2 changes. Counts include comments and
blank lines. The smaller entry files delegate to the following modules.

| Entry | Before | After | Responsibilities moved out |
| --- | ---: | ---: | --- |
| tag_dictionary_dialog.dart | 4005 | 861 | DictionaryBrowser, DictionaryEditor, DictionaryLookup and separate results, toolbar and forms |
| tag_library_panel.dart | 2350 | 807 | LibraryFilter, LibrarySelection, groups, controls, new tags and management dialogs |
| llm_profile_dialog.dart | 1807 | 361 | LlmProfileEditor, provider tree and card, model, pricing and fields |
| dataset_tags_view.dart | 1543 | 727 | Dataset filters and edit dialogs |
| settings_dialog.dart | 1216 | 464 | Appearance, dataset and assistant sections and shared settings cards |
| caption_panel.dart | 1204 | 629 | CaptionItemsView for tags and sentences. The parent retains focus and draft ownership |
| AiApiServer/main.py | 631 | 419 | ModelRuntime for serialized device access and model_parameters for request parsing and model metadata |

The largest new production file is library_group_section.dart at 716 lines.

## Regression coverage

- Check dictionary cache invalidation after edits and collection, normalized
  duplicates, alias preservation, rate limiting, batch cancellation, restart
  and discarding results after disposal. Verify settings changes persist across
  sections, cancelling reset preserves edits and opening the dictionary
  replaces the settings dialog without requiring a workbench.
- Check visible selection ranges, filtered bulk additions and cancelling filter
  changes. Keep caption drafts across tab switches, edit duplicate sentences
  by position and reject stale edit dialogs.
- Check LLM configuration updates against current provider and model identity.
  Preserve concurrent changes and discard connection results from a previous
  provider or endpoint.
- Keep model startup and prediction under one lock. Check cleanup and request
  metadata without loading real model weights or using a GPU.

## Validation and status

Complete. Flutter 3.50.3 and Dart 3.14.3 confirmed. Dependency
resolution and localization generation passed with no generated changes.
All 51 focused dictionary and settings tests passed, including eight new cases.
All 21 backend tests, Ruff, compilation and metadata validation passed.
The panel tests added seven regression cases. The LLM profile tests added
five, with all 16 focused tests passing. The backend suite added two cases.

The final Flutter suite passed 1,116 tests. One case-only extension rename test
skipped because this filesystem is case-sensitive. Formatting passed for 253
Dart files. Static analysis and layer checks found no issues. Localization
status was clean. Tracked diffs and new files passed whitespace checks.
