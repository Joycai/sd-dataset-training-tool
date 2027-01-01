# Settings

[English Wiki](Home-EN.md) · [简体中文](设置-CN.md) · [Data safety and recovery](Data-Safety-EN.md)

Open Settings with the gear at the bottom of the left rail. Most changes save immediately. Confirm caption type edits with **Done**. Conversation limits and optional tools take effect in new conversations.

![Settings Page](https://github.com/user-attachments/assets/57223010-f168-4545-911c-223689433434)

<!-- section: appearance-captions -->
## Appearance and captions

- **Language**
  - Select the application's interface language from the dropdown menu. Currently supports "English" and "中文" (Chinese).
  - The entire UI will update immediately after a change.

- **Theme**
  - Light / dark / follow-system for brightness.
  - Plus **6 selectable accent colors**: Teal (default), Blue, Indigo, Violet, Rose, Green. The chosen color doesn't just tint buttons and highlights — it derives the whole UI's neutral tones (background, panels, hairlines) too, so switching accents effectively re-skins the app.

- **UI Font**
  - System default / HarmonyOS Sans / MiSans.
  - Choosing a non-system font downloads it on demand.

- **Auto-save** is on by default and writes 0.8 seconds after the last edit. Switching images or caption types can still save pending edits when this is off.
- **Caption Extension**
  - Defines the file extension the tool uses when loading and saving the currently **active** caption type.
  - The default value is `.txt`.
  - For example, if you change this to `.caption`, selecting `image1.png` will make the tool look for and load `image1.caption`.

- **Caption Type Management**
  - An image can carry several caption files side by side with different extensions (e.g. a tag-style `.txt` next to a natural-language `.ntxt`).
  - Add, name, and set the extension for each caption type here, and enable or disable it. Edits stay in the dialog until you press **Done** (cancelling or closing it discards everything); the default type cannot be disabled or deleted, and extensions must be unique.
  - Every type picks a **format**, which decides how the whole app parses that type's caption files:
    - **WD14 tags**: comma-separated, editable tag by tag in the tag view.
    - **Anima Tag**: the WD14 grammar plus a trailing natural-language description — `tag, tag, tag. A sentence about the image.` Everything after the period that closes the tag list is one segment: it is never split on its own commas, never counts as a tag, and always stays last, so batch edits (sort, replace, add) and the AI assistant's tag tools cannot disturb it.
    - **Anima JSON**: a structured document; the tag view is read-only, edit it from the text tab or with the assistant's JSON tools.
    - **Prose** splits on periods and Chinese full stops, preserving commas within sentences and repeated sentences.
  - Enabling more than one type unlocks a few extra AI Assistant tools for auditing coverage and reading/writing a specific type's files.

- **Tag Dictionary**
  - ~11k danbooru tags ship with the app, fully offline, matching the same vocabulary the WD tagger emits.
  - The full top-100k dictionary — with aliases, artists and copyrights — can be downloaded with one click.
  - **Edit the dictionary**: edit any tag's translation and note, add tags danbooru doesn't have (with a category, ranked first in completions), import/export glossaries, and clear AI-produced translations in one action while keeping hand-written ones.
  - **Fetch from Danbooru** accepts a wiki, post search or tag listing URL or a tag name. Adopt names or excerpts as a translation or note, or add a missing entry with its category. Updating an entry stores the lookup, adds aliases to custom entries and fills an empty note on an existing translation while preserving unsaved drafts.

<!-- section: ai-settings -->
## AI services and conversations

Set the tagger address in **AI tagging parameters → Server URL** on the workbench. The local default is `http://127.0.0.1:50051`. The LLM settings below serve the assistant, AI grouping and AI translation.

- **LLM backends**
  - The conversation-model configuration used by the **AI Assistant**. Two levels: add a **provider** first (endpoint + API key), then add specific **models** under it (model ID, display name, protocol override, context window, max output tokens, reasoning effort, vision support, and optional per-million-token pricing).
  - Built-in presets: OpenAI Responses, Gemini (native and OpenAI-compatible), DeepSeek, Qwen, Ollama (local, default `http://127.0.0.1:11434/v1`), and Anthropic. The supported wire protocols are Chat Completions, Responses, Gemini, and Messages. A model inherits its provider’s protocol unless overridden.
  - **Reasoning effort**: Default leaves the choice to the endpoint; available levels depend on protocol, model ID, and reasoning parameter format. Chat Completions / Messages also expose a reasoning format selector for compatible endpoints. Temperature is retained only for older saved configurations and is never sent.
  - **Endpoint URLs**: Chat Completions / Responses use a versioned base such as `https://api.openai.com/v1`; Messages accepts the host root or `/v1`; native Gemini accepts the host root or `/v1beta`. Do not paste a full completion URL. Connection tests, model discovery, and capability detection are available in the backend dialog; capability probes send requests and may incur provider charges.
  - **API keys** are stored locally in plain text. Changing scheme (HTTP/HTTPS), host or effective port manually or via a preset clears the old key. Direct edits to the path on the same origin keep it. Clearing the URL or entering an invalid intermediate address can also clear the key. Verify the destination before entering a new key and testing the connection.
  - Switching models below the assistant title starts a new conversation. Changing the model ID, endpoint or key invalidates old probe results. Run detection again if needed.

- **AI Assistant Settings**
  - **Conversation token budget** counts total usage across a conversation. Choose 500K, 1M (default), 2M, 5M or No limit (0). Start a new conversation when the cap is reached. The per-request context window is separate. Older content can be folded and earlier images removed. See the [Usage guide](Usage-Guide-EN.md).
  - **Confirm writes** asks by default before the assistant changes captions, removes library tags or groups, or applies or undoes an image operation. Adding and filing library tags needs no per-item prompt. See [Data safety and recovery](Data-Safety-EN.md) for approval and undo behavior.
  - **Prompt preset management**: add, edit, or remove the saved prompts available from the panel's bookmark-icon menu.
  - **Assistant tools** enable tag library management by default. Tag translation and character sheet rules are off by default. Enabled tool definitions consume context on every turn. Disable unused tools to save space. Manual controls remain available.

<!-- section: data-transfer -->
## Export, import and credentials
In Settings, choose **Data → Export data**, select the sections you need and save the JSON file.

- Select **AI backends**, the **tag library** (groups, colors, grouped and ungrouped tags, custom entries, readable language glossaries and Danbooru records) and **prompt presets** independently.
- If the app cannot list glossary files or encounters unreadable, malformed or newer-format glossaries, the **Partial export** dialog reports a failed scan or lists skipped languages and reasons before saving. Cancel or continue with the available data. Keep your original backup, check permissions and format versions, then export again.
- **Include API keys is checked by default**. Keys are written in plain text. Clear the checkbox and inspect the file before sharing or transferring it.
- Back up dataset files separately. Images, captions, bundled and downloaded dictionaries and the full set of app preferences are outside this export.

Choose sections to restore on import. Providers match by name. Credentials stay with their origin.

| Import mode | Same name, different origins |
| --- | --- |
| Keep what is here | Retain the existing local address and its key. A blank local key cannot be filled from a different origin. |
| Use the file's version | Use the file’s nonempty replacement address and its key. If the backup omits that key, the old key is cleared. |

A stripped backup preserves an existing key on the same origin. On a new device, re-enter missing keys. Check addresses and models before testing a connection.

<!-- section: reset -->
## Reset settings

Select Reset under **About** and confirm. The app stops related tasks, saves pending captions and closes the current dataset. Cancelling leaves settings intact. If a save fails, settings and drafts remain available. Resolve the write error first.

Reset clears preferences including the last directory, tag library, LLM configuration, caption type settings and prompt presets. Images, captions and separately stored dictionaries, translations and Danbooru records remain on disk. See [Data safety and recovery](Data-Safety-EN.md) before resuming.
