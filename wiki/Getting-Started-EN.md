# Getting Started

[English Wiki](Home-EN.md) · [简体中文](入门指南-CN.md) · [Data safety and recovery](Data-Safety-EN.md)

Save your first local caption with Dataset Toolkit. No AI services are required.

Download a desktop package from [Releases](https://github.com/Joycai/sd-dataset-training-tool/releases). To run from source, follow the [Environment & Build Guide](../docs/ENVIRONMENT_GUIDE.md) using Flutter **3.50.3** and its bundled Dart SDK. macOS requires **12.0 or later**.

Shortcuts below use `Ctrl` on Windows/Linux and `⌘` on macOS.

<!-- section: launch -->
## 1. Launch the Application

When you first open the application, you'll see a three-column workbench: an Assets panel on the left, a preview/caption editor in the center, and the tag library and dataset tags on the right. All three columns are draggable and remember their width.

<!-- section: open-folder -->
## 2. Open an Image Directory

- Click **Open Folder** in the middle of the top bar.
- In the system dialog that appears, select a folder containing the images you want to edit.
- The **Assets panel** on the left will scan and display thumbnails of all images in that folder (and its subfolders, if "include subdirectories" is checked).
- If images span several folders, use the **Subdirectory** dropdown to limit tag statistics, batch edits and ordinary assistant image queries and edits. Undo requires all files pending recovery to be in scope. See [Recovery](Data-Safety-EN.md).

<!-- section: select-image -->
## 3. Select an Image

- In the Assets panel, **single-click** any thumbnail.
- You'll notice:
  - The selected image gets a highlight border.
  - The **preview and editor** in the center becomes active and tries to load the caption file matching the image (e.g. clicking `image1.png` looks for `image1.txt`).
  - **Double-clicking** a thumbnail instead opens a separate native preview window that supports zoom, pan, and prev/next navigation.

<!-- section: edit-caption -->
## 4. Edit the Caption

- In the center column, tags are shown as **chips**: each is its own block you can drag to reorder, click in edit mode to rename, or delete with `×` — all of which stay in sync with the underlying comma-separated text.
- You can also edit the raw comma-separated text directly. The standard convention is a comma `,` between tags or phrases.
- **Example**: `1girl, solo, long hair, looking at viewer, smile, bangs`
- Typing a tag by hand brings up danbooru-dictionary autocomplete suggestions — use `↑`/`↓` to select and `Tab` or `Enter` to complete.

<!-- section: library -->
## 5. Use the Tag Library on the Right

- In the **Tag Library** on the right, click a missing tag to add it. In organize mode, clicking selects library items instead.
- **Dataset Tags** counts tags within the current subdirectory scope. Click a tag to filter the gallery.

<!-- section: save -->
## 6. Save Your Work

- Press `Ctrl+S` (`⌘+S` on macOS) to save manually. The editor toolbar shows unsaved changes, saving progress, the last save time or a read or write error.
- Auto-save runs 0.8 seconds after the last edit by default. Saving creates a missing caption. Even with auto-save off, switching images or caption types can save pending changes. Keep a copy of your draft if saving fails and see [Recovery](Data-Safety-EN.md).

<!-- section: optional-ai -->
## 7. Try AI-Assisted Tagging and the AI Assistant

Configure AiApiServer for tagging, or an LLM provider for assistant chat; these are separate connections. Tag translation and character-sheet rule tools must be enabled in Settings before starting a new session. The assistant panel also has an image-processing entry for resize/crop/conversion plans with preview and recovery.

- Open **AI tagging parameters → Server URL** in the caption panel. Use `http://127.0.0.1:50051` for [AiApiServer](../AiApiServer/README.md) on this computer. For tags, select a tagger and press `Ctrl+E` to compare and accept predictions. For prose, a caption model inserts new sentences and skips existing ones. JSON has no such action.
- The ✨ icon in the top bar opens the **AI Assistant** — a floating chat panel that can operate on your whole dataset for you (retagging, bulk re-sorting, translating tags, and more). See the **[Usage Guide](Usage-Guide-EN.md)** for details.

<!-- section: settings -->
## 8. Switch to Settings

- Use the gear at the bottom of the left rail to open [Settings](Settings-EN.md) for language, appearance, auto-save, caption types and LLM providers.

See the [Usage guide](Usage-Guide-EN.md) for filters, shortcuts, batches and the assistant.
