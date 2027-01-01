# Data safety and recovery

[English Wiki](Home-EN.md) · [简体中文](数据安全与恢复-CN.md) · [Settings](Settings-EN.md)

<!-- section: backup -->
## Before a bulk write

1. Copy **images and all companion files** outside the dataset. Image processing copies or renames every regular non-image file in the same directory with a matching stem, ignoring case. For example, `a.png` might bring along `a.txt`, `a.ntxt`, `a.json`, `A.csv` and `a.log`. **Export data** in Settings excludes these files.
2. Check the current subdirectory, caption type and batch targets. Gallery filters only limit operations that explicitly use the filtered list. Try a few copies first and inspect both the report and the saved files.
3. Export the tag library and prompt presets separately. When sharing a backup with AI backends, clear **Include API keys**, which is checked by default. See [Settings](Settings-EN.md).

<!-- section: saves -->
## Saving and changing targets

- Auto-save runs 0.8 seconds after the last edit by default. Disabling it stops the timer. Switching images, folders or caption types and starting bulk edits can still save pending changes. The latest caption type selection takes precedence.
- **Read failed**. An empty editor can stand in for an unreadable file. Copy the original, check UTF-8 encoding and read permissions, then reload. The editor blocks manual and automatic saves until it can read the file.
- **Write failed**. Copy your unsaved text first. Check folder permissions, free space and whether a directory occupies the caption path. Fix the problem and retry the save or switch. A failed switch keeps the original target and draft.
- Single-image AI descriptions insert new sentences only in the editor session that requested them. If you switch images or types or reload, request it again, even if you return to the same image.

<!-- section: batches -->
## Batches and empty results

- A batch keeps the server URL, model and caption target selected at the start. The character sheet threshold query and each image request use that same server. A changed address applies to the next run. Check that you trust the server before sending images.
- In one directory, `a.jpg` and `a.png` can share `a.txt`. Manual bulk edits process the file once and update both rows. If both images are in an AI write batch, it skips and reports the shared target and continues with the other images. For independent captions, back up first, then give the images and matching captions distinct base names.
- Use **Recognize only** to review predictions first. Overwrite replaces existing tags, and character sheet mode rebuilds them. When inference succeeds but all scores fall below the threshold, the server marks the result with `FilteredByThreshold: true`. The client accepts an empty prediction only if every requested model has a matching result in order, with its name, this flag and an empty tag array. **A verified empty prediction can still clear tags in overwrite mode.** Check the threshold, ignore list and preserved tags first.
- If an empty prediction lacks evidence, for example on an older server without this flag, the batch protects existing tags from changes. Check model and label loading and the server version before retrying. An empty prose description counts as a failure and leaves the file alone.
- Reopen the batch from the sidebar to check progress during a background run. Cancellation can finish the current item. Refreshing or rescanning invalidates an older batch. Completed writes remain. Review the counts and interruption message before undoing or rerunning the remaining items.

<!-- section: undo -->
## Approval and undo

| Action | Default approval and recovery |
| --- | --- |
| Assistant caption edits | Each write tool call asks for approval and can affect several images. You can allow all writes for the session or disable confirmation in Settings. Successful caption edits enter workbench history. |
| Assistant library management | Adding, filing and organizing groups require no individual prompts. Removing tags or deleting groups asks by default. Library edits have no workbench undo. Keep an export. |
| Manual tag merge with caption rewriting | The library merges first. Only successful caption rewrites can be undone. The library remains merged after a failed write or undo. |
| Translations and notes | These have no caption history. Clearing AI translations cannot recover previously overwritten text. |
| Image processing | Preview the destination paths for images and companions. Use the separate operation ID to inspect, recover or undo the operation. Resolve conflicts if a source or output changed. |

Replacing originals clears caption undo and redo history once changes are logged, even if the batch stops early. Successfully undoing the replacement clears that history again. Writing to a new directory and undoing that output preserve caption history.

Use the top bar for undo and redo. Outside text fields, use `Ctrl+Z`, `Ctrl+Shift+Z` or `Ctrl+Y` (`⌘` on macOS). Text fields have their own edit history. The assistant’s undo tool only handles the most recent caption operation and only if the assistant made it. Workbench history holds up to 50 operations by default. Opening another dataset, resetting or restarting clears that history.

**Switching folders does not narrow history entries.** Caption undo and redo check the entire history entry. Image undo by ID checks only the journal entries still awaiting recovery. Replay is blocked in full if any file being checked falls outside the selected folder. Switch back to all directories and verify the affected files before retrying.

An AI write batch blocks manual bulk edits and history replay while it runs. Undo and redo compare each file with the recorded text. A conflicting file is skipped, but others may already be restored. Back up and compare the conflicting versions first. To continue, resolve conflicts or fix write errors and **retry the same operation before starting another bulk edit**. A partial failure leaves the operation on its original history stack. Undo or redo may recreate a missing caption file. Undoing a bulk addition can leave a newly created caption file empty.

<!-- section: reset -->
## Reset and restore

**Reset Settings** first stops related tasks, saves pending captions and closes the dataset. If saving fails, reset stops and retains settings and drafts. Cancelling the confirmation leaves settings unchanged. A successful reset clears preferences, the last folder, caption types, tag library, LLM settings and prompt presets. Images, captions and the separately stored dictionary, translations and Danbooru records remain on disk.

To resume, [import your backup](Settings-EN.md), check credentials, configure the caption types you need and reopen the dataset. Restore caption contents from your dataset backup.
