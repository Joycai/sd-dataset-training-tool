# Usage Guide

[English Wiki](Home-EN.md) · [简体中文](使用详解-CN.md) · [Settings](Settings-EN.md) · [Data safety and recovery](Data-Safety-EN.md)

<!-- section: shortcuts -->
## Workbench and shortcuts

Drag the dividers to resize the three columns and the preview area. Toggle the side panels from the top bar. The left rail opens the navigator, tag library, dataset tags, batch tagging, dictionary and settings. On macOS use `⌘` in place of `Ctrl`.

| Shortcut | Action |
| --- | --- |
| `Ctrl+S` | Save the current caption |
| `Ctrl+E` | Tag or describe the image according to the active format |
| `Ctrl+F` / `Ctrl+D` / `Ctrl+I` | Focus library search / open dictionary / toggle assistant |
| `←` / `→` | Previous / next image |
| `[` / `]` | Move the insertion anchor backward / forward |
| `Ctrl+Z` / `Ctrl+Shift+Z` or `Ctrl+Y` | Undo / redo a recorded caption operation |

Leave text fields before using navigation, anchor or workbench undo shortcuts. Auto-save is on by default. Switching images can still save pending edits when the timer is off.

<!-- section: assets -->
## Left: Assets Panel

- **Thumbnails**. Use the bottom slider to select 1–6 columns. One column shows filenames and status in a list. Two or more show a grid. Toggle between fitting and filling the thumbnail.
- **Include subdirectories** in Settings enables recursive scanning. Refresh an open folder to rescan it.
- **Subdirectory switcher** lists the folders that directly contain images and their counts. Selecting one limits tag statistics, global batch edits and ordinary assistant image queries and edits to images directly in that folder. Nested folders have separate entries. Undo checks the original operation as explained below.
- **Refresh**: If you have added or removed images from the directory externally, click the refresh button to reload the content.
- **Image Preview**: **Double-click** any thumbnail to open a separate preview window.

### Preview Window

- **Zoom & Pan**: Use the **mouse scroll wheel** to zoom in and out, and **press and hold the left mouse button** to pan the image.
- **Image Navigation**: Click the `<` and `>` buttons on the sides of the window to quickly navigate back and forth through the entire image list without closing the window.
- **Reset View**: If the image is zoomed or moved out of view, click the "Fit to Screen" button at the bottom to reset its state.
- **Save Image**: Click the download icon to copy the current image to your Downloads folder under its original name. The app skips the copy if the destination is the original image. **It overwrites any other file with the same name**, so move any copy you want to keep first. When exporting settings, the tag library or the dictionary as JSON, choose a destination in the save dialog.

### Tag Filter Expressions

Tag filtering on the left is not a single has/lacks toggle — it's a nestable boolean expression:

- Each filter group can hold several **has tag / lacks tag** conditions, and all conditions in a group combine with a single **AND** or **OR** (think of a group as one pair of parentheses).
- Groups can nest inside other groups, letting you build arbitrarily complex parenthesized expressions like "(has A and has B) or (lacks C)".
- You can flip a group's AND/OR at any time, "dissolve" a sub-group back into its parent, or delete any condition or group.
- An empty group imposes no restriction; the filter result applies live to the gallery and thumbnail grid on the left.

<!-- section: caption-editor -->
## Center: Preview & Caption Editor

The heart of the center column is the **tag view**, which powers the whole tag management system.

### Multiple Caption Types & Sentence Mode

An image can carry several caption files side by side with different extensions (e.g. a tag-style `.txt` next to a natural-language `.ntxt`), configured under **Caption Type Management** in Settings — where you enable, name, and set the extension for each. The rest of the app (gallery, editor, batch tools) always works against whichever type is currently **active**.

Every type also declares a **content format**, which is what decides how the whole app parses and rewrites its files — the format, never the file extension:

- **Tags**: comma-separated danbooru-style tags. The default.
- **Anima Tag**: the tag grammar with a natural-language description appended — `tag, tag, tag. A sentence about the image.` The description gets its own field under the tag grid rather than a chip among the tags, because it is not a tag: it is never split on its own commas, never counted in the tag total, and always written last. Every tag-level operation (drag-to-sort, batch sort/replace/add, the assistant's tag tools) works on the tags and leaves the sentence exactly where it is.
- **Prose (sentence mode)** lets you edit the entire caption manually in the text tab. The Sentences tab splits on `。` or on periods followed by whitespace or the end of the text. It keeps punctuation and repeated sentences together with any commas inside each sentence. You can edit, drag or delete individual rows. Sentence edits and AI rewrites trim each sentence and join sentences with one space, except after `，` or `。`. Check the text tab to restore any special formatting.
- **JSON**: one JSON document per caption. The tag views give way to a read-only highlighted JSON view and tag-level rewrites in the UI are refused — a flat list of tags cannot be assembled back into a document. These captions are edited as text, or through the assistant's JSON tools (below), which can both restructure them and edit the tags inside them.

### Tag Comparison System

Edit image tags in the center panel. Collect and reuse tags in the library on the right.

1. **Image Tags**
    - This area displays all the tags that the current image possesses.
    - **Reorder** by long-pressing and dragging a tag. Sort mode starts dragging immediately. Switch back to edit mode to edit or delete.
    - **Edit** by clicking the tag in edit mode.
    - **Delete**: Click the `x` icon on a tag to remove it from the image.
    - **Insert anchor**: Tap the small handle beside any tag to make it the "anchor". Every tag added afterward — typed by hand, clicked from the tag library, or accepted from an AI suggestion — is inserted right after it, and the anchor then jumps onto the tag just inserted, so a whole sequence lands in click order. The anchor is remembered *by tag name* across images: switching images reactivates it if that image has a tag of the same name, and otherwise falls back to appending at the end without forgetting the remembered name; deleting the anchored tag also falls back to append-at-end for that image.

2. **Common Tags**
    - This is your "master tag library" for storing the most frequently used tags across all your datasets, organized into custom-colored groups.
    - **Toggle a tag** in browse mode with a single click. Check whether the image already carries it before clicking.
    - **Management**:
      - **Add (+)**: Opens a dialog for you to paste comma-separated text to **incrementally add** new common tags.
      - **Delete** in organize mode by selecting tags and clicking Delete at the bottom.
      - **More** offers paste-and-replace, file import, library or group export and clearing the library. Export a backup first.
      - **Organize mode**: In organize mode, up/down arrows next to each group's header step it one position at a time through the global group order (with a slide animation); tapping a group's color dot opens either a preset-swatch palette or a full color picker. See "Living with a large library" below.

3. **New Tags**
    - This area appears automatically if the current image's tags contain any that are **not** in your "Common Tags" library.
    - **Add to the library** by clicking one new tag. Add all uses the new tags visible after filtering.

### Living with a large library

Once the library passes a few dozen tags, one flat wall of chips stops being useful. The right column answers that in three layers: narrow it while browsing, move things in bulk while organizing, and — when there is no time to file anything — let the model propose a first pass.

#### Browsing: fold, cap, filter

- **Fold a group**: click its header. The folded state is **remembered across restarts**. The toolbar's fold icon collapses or expands every section at once.
- **Two rows per group**: each group lays out at most two rows of tags; the rest go behind `+N more`. Open it to see the whole group, "Show less" to go back. This is **temporary** state, unlike folding — "let me see the rest" and "I never look at this group" are different statements.
- **Per-group usage**: `6/9 used` in the header means 6 of that group's 9 tags are already on the **current image**. It describes the group, so a filter never makes it lie.
- **Status filter**: four pills below the search box, all relative to the current image:
  - **All** — no filtering.
  - **Used** — only library tags the image already carries.
  - **Unused** — only the ones it is missing.
  - **New** — only tags the image has that the library does not (the same set as the "New Tags" block, in the same amber).
- **Current dataset only**: hides library tags this dataset has never used and says how many it hid. A library shared across several datasets does not need to be spread out in full every time. The switch only appears once a dataset is open.
- **Chinese / pinyin search**: besides the tag itself (`long hair` and `long_hair` are interchangeable), the filter matches its **translation**, the translation's **full pinyin**, and its **initials**. With "长发" stored for `long_hair`, any of `长发`, `changfa`, `chang fa` or `cf` finds it.

#### Organize mode: moving things in bulk

The checklist icon in the toolbar enters organize mode. Clicking a tag no longer applies it to the image — it selects it (a faint wash over the panel says the mode changed).

- **Selection**. Click to toggle, or Shift-click a range of visible tags across groups. This skips collapsed groups and tags behind “more”. Earlier explicit selections can survive folding or filtering, so check the count.
- **The bottom bar**:
  - **Move to group** — send the selection to a group in one step, or to a new group, or back out to ungrouped.
  - **Merge into…** lets you name the surviving tag, initially the first tag selected. The library merges first. **Rewrite dataset captions too** then replaces tags in captions within the current scope. Only successful caption edits enter undo history. The library stays merged even if a file write fails or you undo the caption edits.
  - **Delete** — remove the selection from the library (the dataset is untouched).
- **Drag to file**: drag a selection straight onto any group header and drop. Empty groups show a dashed drop zone.
- **Right-click** still works on a single tag without disturbing the selection.

#### AI grouping

Click the star on Ungrouped and select an LLM. The app sends the tags, available translations and existing group names to that provider for suggestions.

- It **reuses your existing groups** wherever it can, and only invents a category when a batch really needs one (those are marked "new").
- Every row is **confirmed separately** — a check accepts, a cross ignores — or use "Accept all" / "Ignore all".
- **Nothing changes until you accept it.** The model never rewrites the library and leaves you to roll it back.
- The app estimates batch size from available context and detected output limits, reserving room for a tool response. It splits oversized batches and reports individual items that still cannot fit. Other usable suggestions remain available. Check long tags, translations and model limits before retrying. Network errors can still end the run.

### Tag Autocomplete & Your Own Tags

Typing a tag by hand brings up danbooru-dictionary suggestions in real time, ranked by post count and coloured by category:

- `↑`/`↓` moves through the candidate list, `Tab` or `Enter` completes the selected one, `F1` opens that tag's wiki page directly (only while the list is open).
- Completions are inserted using the style settings you've set for the AI tagger (underscore-to-space, escaped parentheses, etc.), so hand-typed and AI-suggested tags never end up spelled two different ways.
- **Your own tags**: tags used in the current dataset, or held in the common tag library, that danbooru's dictionary has never heard of (custom trigger words, your own character names) are suggested too, marked with a hollow dot and "your tag · N images in this dataset". They're guaranteed a slice of the candidate list rather than being crowded out by a run of danbooru tags sharing a prefix, and are inserted exactly as you spelled them, with no style conversion. A dataset tag needs to appear on at least **5 images** before it's suggested, so typos don't get fed back to you; tag-library entries are exempt from that threshold since adding one there was already a deliberate choice.

### Tag Lookup & Translations

- **Right-click** any tag (in the editor or the library) to see its danbooru post count and jump straight to its wiki page or a post search. Tags the dictionary has never heard of report how many images in this dataset use them — forty means it's yours, one usually means a typo.
- **Tag translations**: give a tag a translation in the app's current language, shown beside it (or on hover only, or off entirely). Translations are **display-only and never written into a caption file**; each language keeps its own glossary, stored separately from the tag dictionary itself, and can be imported/exported independently. The completion list and the right-click menu also search *by* translation — searching "长发" finds `long_hair`.
- **Update from danbooru**: with a tag selected in the dictionary manager, "Update from danbooru" fetches its `other_names` and wiki excerpt and writes them into the entry — other names join a custom entry's aliases, and the wiki excerpt fills an empty note. **Nothing you typed is ever overwritten.** Fetched records persist across sessions and travel with the settings' data export.
- **Danbooru batch update**: the button at the bottom of the dictionary manager runs the same fetch over every tag the list on the left is currently showing (the search box, the filter segments and the dataset toggle double as the batch's scope controls), skipping tags that already have a record. A tag danbooru does not have gets marked and later batches skip it automatically — a manual "Update from danbooru" on that tag re-checks. Requests go out one at a time with a pause, so a long list takes a while; you can stop anytime and the next run picks up where it left off.

### AI Compare Mode

Open **AI tagging parameters → Server URL** in the caption panel. For [AiApiServer](../AiApiServer/README.md) on this computer, use the default `http://127.0.0.1:50051`. Select a tagger, press `Ctrl+E` and compare predictions with existing tags. Accept or reject individual tags or apply them all. Batch **Recognize only** caches predictions for later review. Exit comparison mode from the top bar. Taggers offer a confidence threshold. Models are grouped by purpose and show size, language and capabilities when supplied by the server.

**The model has to match the caption type**, and the check runs in both directions: picking a caption model while the caption type is tags (or Anima Tag) refuses the run with a hint to pick a tagger, exactly as picking a tagger under a prose type refuses it the other way. A description written into a tag caption would arrive as one long tag, and the next time the caption is read every comma inside that sentence becomes a tag boundary. A server that reports no model category (an older build) is trusted and runs either way.

Single-image **AI describe** uses a caption model such as JoyCaption or Florence2. It inserts sentences and skips those already in the editor. A new sentence repeated in one response may be inserted more than once. This action skips the tag comparison view. For JSON captions, use the assistant’s JSON tools.

**Batch AI description** offers append and overwrite. Append skips both existing sentences and duplicate new sentences in the response. Overwrite replaces the sentence list, keeping the model’s order and repetitions. If the resulting list matches the original, even with different spacing, the batch counts the file as unchanged and leaves it intact. An empty description counts as a failure and leaves the file alone. Prose mode hides tag thresholds, ignored tags and preserved tags. Recognize only and Sheet temporarily fall back to append. A mismatched model disables the start button.

Tag batches can use the full scope or filtered results. Choose append, overwrite, recognize only or character sheet rules. Read about [shared captions, empty predictions and interrupted batches](Data-Safety-EN.md) before writing.

<!-- section: assistant -->
## AI Assistant

The ✨ icon in the top bar opens the **AI Assistant** — a chat panel that can operate on your whole dataset for you.

### The Panel Itself

- It's a **floating** panel, not a fourth column — freely draggable and resizable, docked bottom-right by default, and collapsible to just its title bar with one click. Its position, size, and open/closed state are all remembered, and it never squeezes the width of the center column.
- A button under the panel title shows the current model's name and opens a dropdown of every configured backend/model.

### Multiple Backends & Switching

Reasoning effort follows the selected protocol and model. Leave it at **Default** to use endpoint defaults, or choose an available level. Temperature is no longer sent. Provider credentials are shared; each model can override the provider’s protocol. See [Settings](Settings-EN.md) for endpoint configuration.

- Supports **OpenAI Chat Completions / Responses**, **native Gemini / its OpenAI-compatible endpoint**, **Anthropic Messages**, and local **Ollama** through its OpenAI-compatible endpoint. These are all set up under **LLM Backends** in Settings: add a provider first (endpoint + API key), then add specific models under it (per-model protocol, context window, max output, reasoning effort, vision support, optional pricing).
- Switching backends from the panel **always starts a brand-new session** with no carried-over context — the tool set and context window are tied to the specific model, so continuing old history across a model switch isn't reliable.

### Image Preprocessing and Recovery

Use the image-processing button in the AI Assistant panel, or ask the assistant to prepare a plan:

- **Local processing** supports resizing (fit, crop or pad), cropping by coordinates and PNG / JPEG conversion. A prefix replaces the original stem with the prefix and a five-digit sequence number in plan order. For example, `train` produces `train_00001.png`.
- **Companion files** include every regular non-image file in the same folder with the same stem, ignoring case. Even with no matching caption type enabled, `a.txt`, `A.csv` and `a.log` are copied or renamed with `a.png`. If `a.jpg` is also present, the app rejects the plan. Check the paths in the preview and move unrelated files away first.
- **AI processing**: use AiApiServer foreground masks for background removal or foreground-bound cropping. Named-object detection is not supported.
- **Review before applying**: up to 200 images per plan, with output to a new directory outside the source dataset by default; replacing source files is optional. Review before/after previews and output paths before applying. Caption content is not automatically rewritten to match changed image content.
- **Recovery and undo** use a separate image operation log. Even after a restart, use the operation ID to check status, recover interrupted work or undo it. Resolve conflicts first. Workbench `Ctrl+Z` handles caption history only. Replacing originals clears caption undo and redo history once changes are logged. Successfully undoing a replacement clears that history again. Writing to a new directory and undoing that output preserve caption history.

### What It Can Do

Read-only/query tools: dataset overview (image counts, caption coverage, tag vocabulary, active subdirectory scope), tag search with paginated image browsing, and reading multiple images' captions.

By default, the assistant asks before a tool call rewrites captions. One call can affect many images. Review its scope first. Allowing all writes for the session or disabling **Confirm writes** bypasses these prompts. The caption edits below enter workbench history. Undo skips conflicting files and reports the conflict. See [Data safety and recovery](Data-Safety-EN.md).
- **Edit tags in bulk**: one call carrying the rules — add tags, remove tags, rename tags — rewrites every caption in scope and undoes as one operation. Added tags can go at a position (start, end, a specific index) or beside an anchor tag, and images without a caption file get one created. The sweep narrows with the same filters the image listing takes (must have these tags, must not have those, filename query, untagged only). Matching folds case and underscore/space differences while each file keeps its own spelling, unless a rename changes it. It targets the active caption type by default, or another tag-format type by extension without switching first. The result lists every added, removed and renamed tag with how many captions it came out of.
- **Re-sort every caption's tag order in one pass** against a priority list — much faster than adjusting images one at a time.
- Overwrite a single image's caption.

With more than one caption type enabled (or a single type that isn't tag-format), a few extra tools appear: auditing which type each image has (and which are missing it), reading/writing a specific type's raw text (e.g. "write a natural-language sentence from this image's WD14 tags"), and:

- **Convert into a tag-list type in bulk** (WD14 tags ⇄ Anima Tag, and JSON → either). **Going back from JSON** is what a dataset captioned as Anima JSON needs before it can train a LoRA: give a field order and each document is flattened into a tag line in that key order. Keys left out of the order don't lose their tags — they're appended after and named in the result. The natural-language key has to be named separately, or its sentence gets comma-split into bogus tags; it becomes the trailing sentence when the target is Anima Tag, and is dropped **and counted** when the target is plain tags. The rules are given once for the whole dataset — tags to drop, tags to rename, one spelling style (underscores or spaces), whether parentheses are escaped, a priority order, and a trigger word to put first — and the tool rewrites every caption itself. Nothing is invented: every output tag comes from the source or from the trigger word. An Anima Tag description is carried over when the target is Anima Tag too, and dropped **and counted** when the target is plain tags. The result lists each dropped and renamed tag with how many captions it came out of, so the whole conversion can be checked from one answer — and a drop rule that matched nothing is visible by its absence rather than passing as "there were none". The whole batch undoes as one operation.

When a JSON-format type is configured, three more tools show up:

- **Inspect the structure**: sweeps that type's JSON across the dataset and reports which keys the documents carry, how many images have each, whether it holds a string or an array, how many tags live under it with a few examples, which top-level key orders occur, and which files don't parse at all. A restructure is planned from this rather than guessed at from batches of raw reads.
- **Restructure in bulk**: rewrites the whole dataset's (or a filtered subset's) JSON captions into a new shape — **renaming fields, changing their order, moving tags between them**. You describe the target shape once (the ordered fields, where each one's tags come from, and a catch-all for the rest) and the tool assembles every document itself, so the output is always valid JSON, always in the field order you declared, and carries exactly the tags the file already had — nothing reworded, dropped or invented. If a rebuilt document wouldn't come out with the same tags, that image is skipped and reported instead of written. Content that isn't tags (a natural-language description) goes into a "preserve" field, whose old value is carried over untouched. The whole batch undoes as one operation.
- **Edit tags in bulk**: leaves the structure alone and changes the tags themselves — **adding tags to a field, removing tags, renaming tags**. This is the only route to a dataset-wide tag rewrite on JSON captions: the ordinary tag batch tools (bulk tag editing, sorting) all refuse a JSON type, because they would flatten the document into a comma line. The rules are given once and matching ignores case and underscore/space differences; a rename that lands on a tag the field already carries merges into it instead of writing it twice, and adding a tag a field already has is not duplicated. The document's keys, their order, and every value no rule matched are kept exactly as they were — natural-language fields included: text that matches no rule comes out byte-identical, and a "skip fields" list can put prose fields like `nl` entirely out of reach. The result lists every added, removed and renamed tag with how many captions it came out of. The whole batch undoes as one operation.

The single-image tools `write_caption` and `write_caption_file` have an optional `expect_same_tags` check, **off by default**. Set it to `true` to reject a write if the tags differ from the current file. For JSON with non-tag fields such as a description, use `write_caption_file` and list the keys to exclude, such as `nl`, in `ignore_keys`. This check does not protect the contents of excluded fields.

With a vision-capable model configured, the assistant can look at a handful of images directly for a spot check — this is fairly token-expensive, so it's meant for spot checks rather than sweeping the whole dataset.

### Tag Library Tools

The assistant can also tidy the **tag library** itself — the curated set in the right panel, not the dataset. Ask it to categorize the library and it reads the current groups, then files the tags in a single pass: existing groups are reused, new ones are created (with an automatic color) only when a batch really needs them, and membership stays exclusive. It can also add tags to the library (optionally straight into a group), remove tags, and delete a group (whose tags fall back to Ungrouped).

The groups' own appearance is its business too:

- **Rename and recolor**: one call changes a group's name, its color, or both. Colors can be named (blue, purple, pink, orange, mint, gold, slate, brown — the same swatches the color dot offers in organize mode) or given as `#RRGGBB`. The assistant sees each group's current color when it reads the library, so "make these groups easier to tell apart" is a request it can actually act on.
- **Reorder groups**: one call sets the whole top-to-bottom order of the sections (the same order the up/down arrows step through in organize mode). Groups left out of the list keep their relative order behind the ones named, so lifting one group to the top only takes its name.

The assistant can add and group library tags and rename, recolor or reorder groups without individual prompts. **Removing library tags and deleting groups** require confirmation by default. Library actions leave image captions unchanged and have no workbench undo. Deleting a group returns its tags to Ungrouped.

The difference from **AI grouping** on the Ungrouped header: that button is a one-shot pass over ungrouped tags with a row-by-row review. The assistant is the conversational version — you can tell it what the groups should be, have it reorganize existing groups, or fix one thing at a time.

### Tag Translation Tools

The assistant can bulk-fill translations for the dataset's untranslated tags: it lists them busiest-first, looks characters/copyrights/artists up on danbooru's `other_names` rather than inventing a name, doesn't overwrite existing translations by default, and writes at most 200 entries per call, with a per-conversation cap on how many times it can query danbooru. None of this touches a caption file. Translation tools are off by default and take effect in a new session. Translation writes require no per-item approval and have no caption undo. Clearing AI-generated entries in the dictionary cannot restore older text that was overwritten.

### Prompt Presets & Built-in Skills

The bookmark-icon menu next to the input field has three sections:
- A **skills** section at the top (currently just the Character Sheet skill, below).
- **Built-in prompts** in the middle: ready-made starting points shipped with the app, currently four aimed at the Anima model's caption formats — "WD14 tags to Anima Tag" (rewrites the tag captions produced by WD14 tagging into the Anima Tag order — quality → count → character → series → artist → appearance → tags → environment, then a period and a natural-language sentence — giving artist tags their `@` prefix on the way; requires an Anima Tag–format caption type configured in the caption type settings), "Anima Tag to WD14 tags" (the reverse, for training a LoRA on a dataset you captioned for Anima: drops the trailing sentence, strips the `@` off artist tags, escapes parentheses in tag names, and prunes the quality/rating/year and meta vocabulary that should not be baked into a LoRA), "WD14 tags to Anima JSON" (converts the tag captions produced by WD14 tagging into Anima's simplified JSON caption format in one pass; requires a JSON-format caption type configured in the caption type settings) and "Reorder Anima JSON fields" (restructures existing JSON captions into the standard quality → count → character → series → artist → appearance → tags → environment → nl field order). Like any preset they only fill the input, so you can add fixed values (quality, artist, character name) before sending.
- Your saved **prompt presets** below it — clicking one just fills the text into the input (appended after whatever you've already typed), it never auto-sends, so you can add a detail before running it.
- The same menu has a "manage prompt presets" entry, which you can open and edit any time, even while the assistant is mid-run.

### Character Sheet Skill (built in)

A two-stage workflow for the common problem of "a character's fixed traits should be written on every image, but whether a garment gets written depends on whether the tagger actually spotted it":

1. **Plan the rules (inside the assistant panel)**: open the skill and fill a one-shot form — rule-set name, trigger word, fixed "identity" traits (hair color/style, eye color, etc. — written regardless of what the tagger sees), each garment's tags and evidence rule, any tags to strip as conflicts, free-form notes, and a sample size (4–30 images, default 12). Clicking Start has the assistant sample the dataset with the tagger to learn its actual vocabulary, work out whether each garment's evidence really showed up in the sample and which tags conflict with the fixed identity traits, then produce a set of "merge rules" for you to review — **no caption is written at this stage**. The review card marks each garment with whether its evidence fired in the sample (garments that never showed evidence are flagged "never written").
2. **Apply the rules (in the Batch Tagging dialog)**: once you're happy with the rules, open Batch Tagging, choose **Sheet mode**, pick that rule set, and set an evidence-confidence threshold. This re-runs the tagger across the (optionally filtered) dataset and writes captions per the rules: trigger word first → identity tags always → each garment only when evidence was found this time (replacing the evidence tags) → everything else left as-is, while conflict tags are stripped unconditionally.

If no rule sets exist yet, the Batch Tagging dialog will tell you to run this skill in the assistant first.

### Session Token Budget

- **Cumulative usage** counts the entire conversation. Choose 500K, 1M (default), 2M, 5M or No limit. The app checks usage before each turn, so the last turn may carry the total past the cap. The input area shows usage. A higher cap applies to a new conversation.
- **Per-request context** reserves room for the reply, tools and protocol overhead. If the input grows too large, the app folds older tool results and conversation text and may remove whole earlier exchanges. History retains at most the four most recent images. Text placeholders replace older images without touching the files. Compaction does not refund tokens already used.
- **Still over budget**. The assistant stops before sending if the endpoint was found to truncate silently or the history still contains reasoning that must be replayed intact. Other endpoints may receive the request and reject it. Start a new conversation, narrow the task or disable unused tools, then supply the essential details or images again.

### Long Runs and the Turn Limit

The assistant pauses after every 24 model turns in a request. Working through a dataset one image at a time costs a turn per image, so long jobs reach that ceiling legitimately — instead of stopping there, the assistant asks whether to keep going. Choose **Continue** for another 24 turns, **Stop here** to end the request, or type a reply to continue with extra instructions (e.g. "skip the ones already done"), which the assistant reads before its next turn. It asks again at every ceiling, so an unattended loop can never run away; the token budget above still applies throughout.

### When a Request Fails

A timeout, connection failure or API error produces an error card. Use **Try again** when available to continue the conversation. Earlier results may have been folded. Check completed writes before repeating an operation. If the token cap is reached or three consecutive tool calls fail, start a new conversation or adjust the instructions.

### Subdirectories and operation history

Ordinary assistant image queries and edits follow the current folder. Caption undo and redo check the entire history entry. Image undo by ID checks only the journal entries still awaiting recovery. If any file being checked falls outside the selected folder, the app refuses the entire replay. Switch back to all directories, review the affected files and their count, then retry. Even after the scope check passes, file conflicts may still cause a partial restore. See [Data safety and recovery](Data-Safety-EN.md).

<!-- section: dataset-tags -->
## Right: Dataset Tags Panel

- **Global aggregation**: all tags across the dataset with occurrence counts, with a toggle to sort by count or alphabetically.
- **Click to filter**: clicking a tag filters the gallery on the left (the same mechanism as the boolean expression filter above).
- **Add tags globally**: a toolbar button opens a dialog where you type one or more comma-separated tags and choose where to insert them — start, end, or a specific 1-based position — with an option to scope the sweep to just the currently filtered images if the gallery is filtered. Images without a caption file yet get one created.
- **Bulk edits** rename or delete a tag in the current scope. Check the operation name and [conflict handling](Data-Safety-EN.md) before undoing.

<!-- section: workflow -->
## Recommended Workflow

1. Configure the dictionary, theme, caption types and optional LLM in Settings. Set the AiApiServer address in AI tagging parameters.
2. Use "Import/Replace" to pre-populate your "Common Tags" library with your frequently used tags, organized and colored into groups as needed.
3. Open an image directory; if images are spread across subfolders, switch to a specific subdirectory if that's what you want to work on.
4. Single-click an image and observe the colors in the "Common Tags" area:
    - Single-click the missing tags you want to add and verify the result.
5. Check the "New Tags" area. If you think a new tag is generally useful, **single-click** it to add it to your common library.
6. In the "Image Tags" area, **drag and drop** tags to adjust their order, or set an **insert anchor** to drop a whole sequence of tags in place.
7. For overwrite-style tagging or the Character Sheet workflow, use AI-Assisted Tagging's batch features; for dataset-wide renames, tag translation, or anything more involved, just tell the **AI Assistant** what you need.
8. Press `Ctrl+S` to save, check the status, then leave the text field and press `←` or `→` to change images.
