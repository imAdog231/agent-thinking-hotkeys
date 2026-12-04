---
name: thinking-hotkeys
description: Configure, troubleshoot, and self-heal unified model-picker (Alt+Q) and thinking/reasoning effort hotkeys (Alt+1 Low, Alt+2 Medium, Alt+3 High, Alt+4 Extra High / Xhigh) across Antigravity 2.0, OpenCode (Desktop & TUI), and OpenAI Codex (CLI, Desktop, VS Code Extension). Use when installing hotkeys, re-applying patches after software updates, diagnosing broken DOM selectors/plugins, or adapting Codex versions automatically.
---

# Thinking & Model Hotkeys — Cross-Tool Agent Skill

This skill provides deterministic installation, version detection, and post-update self-healing instructions for unified keyboard shortcuts across **Antigravity 2.0**, **OpenCode (Desktop & TUI)**, and **OpenAI Codex**.

Default bindings:
- **`Alt+Q`** — Open / toggle Model Selector
- **`Alt+1`** — Reasoning / Thinking Depth: **Low**
- **`Alt+2`** — Reasoning / Thinking Depth: **Medium**
- **`Alt+3`** — Reasoning / Thinking Depth: **High**
- **`Alt+4`** — Reasoning / Thinking Depth: **Extra High / Xhigh**

---

## 1. Architecture Differences & Known Pitfalls

| Tool & Surface | Architecture | Hotkey Mechanism | Key Pitfalls |
| :--- | :--- | :--- | :--- |
| **Antigravity 2.0 (Desktop)** | Standalone Electron app (`$env:LOCALAPPDATA\Programs\Antigravity\resources\app.asar`) — **NOT** VS Code IDE | Pure Node.js ASAR patch into `dist/preload.js` with SHA-256 `integrity` recalculation | 1. Does **not** read `%APPDATA%\Antigravity\User\keybindings.json` and has no `openEditorAtIndex` / VS Code Command Registry.<br>2. Bottom composer has ONE merged model button (e.g. `Gemini 4 Neon Medium`). Clicking opens Level 1 model list; **Level 2 thinking depth submenu only opens on hover** over the active model row.<br>3. `Antigravity.exe` locks `app.asar` while running.<br>4. Never overwrite an existing `app.asar.bak` (may belong to third-party i18n/meter patches); use `app.asar.pre-hotkeys.bak` instead. |
| **OpenCode Desktop** | Electron app with local experimental GUI plugin loader | Local CommonJS plugin `~/.config/opencode/desktop-variant-hotkeys/gui-experimental.cjs` using `@opencode/plugin/gui`, registered in `~/.config/opencode/opencode.json` under `"plugins"` | 1. **Do NOT patch `app.asar`** — use the native `./gui-experimental` plugin export.<br>2. Uses `ctx.commands.run("model.choose")` and `ctx.screen.current()?.composer?.setVariant(variant)` (`low`/`medium`/`high`/`xhigh`).<br>3. Survives app updates, but `./gui-experimental` is an experimental API that could rename properties in future major versions. |
| **OpenCode TUI (CLI)** | Terminal UI with TypeScript plugin & `cli.json` keybinds | `~/.config/opencode/cli.json` (`keybinds["model.list"]`, `plugins: ["./variant-hotkeys"]`) + `~/.config/opencode/variant-hotkeys/tui.ts` using `@opencode/plugin/tui` | 1. TUI reads `cli.json` (not `opencode.json`) for TUI keybinds and TUI plugins.<br>2. Package must export `"./tui": "./tui.ts"` with `"type": "module"`.<br>3. Uses `context.keymap.layer(...)` and `context.ui.model.variant.set(variant)`. |
| **OpenAI Codex** | Separate CLI (`codex`), VS Code Extension (`openai.chatgpt`), and Windows Store Desktop app (`WindowsApps\OpenAI.Codex_*`) | **Experimental**: CLI uses `~/.codex/config.toml` (`model_reasoning_effort`), per-profile overlay files `~/.codex/<profile>.config.toml`, `-c`, and `/model`; VS Code extension uses standard `keybindings.json` | 1. **Never fabricate Command IDs or non-existent `keybinds` keys.**<br>2. Verify whether the user's installed Codex version added native effort hotkeys before applying workarounds.<br>3. Do **not** blindly modify `C:\Program Files\WindowsApps\OpenAI.Codex_*` (TrustedInstaller-protected and wiped on Store updates). |

---

## 2. Codex Auto-Detection & Self-Adaptation Procedure (For Codex Agents)

When a Codex agent loads this skill on a user's machine, execute these steps **in order** without guessing:

1. **Detect installed Codex surfaces and versions:**
   - **CLI**: Run `codex --version` and `codex --help`. Check `~/.codex/config.toml` and `~/.codex/*.config.toml`.
   - **VS Code Extension**: Search `~/.vscode/extensions/openai.chatgpt-*/package.json` (or Cursor/Windsurf extension dirs) and inspect `contributes.commands` and `contributes.keybindings`.
   - **Desktop App (Windows)**: Check `Get-AppxPackage -Name "*Codex*"` (read-only) to confirm whether Store Desktop is installed.
2. **Verify native hotkey capabilities first (do not assume):**
   - **CLI**: Inspect `codex --help` and config schema/docs for any newly introduced TUI keybinding section or reasoning-effort shortcut.
     - If native TUI keybinding config exists in this version: bind `Alt+Q` (model picker) and `Alt+1..4` (reasoning effort) natively in `~/.codex/config.toml` after backing up `config.toml`.
     - If **no** native effort keybinding exists: install the 4 non-destructive profile overlays (`~/.codex/effort-low.config.toml`, `effort-medium.config.toml`, `effort-high.config.toml`, `effort-xhigh.config.toml` with `model_reasoning_effort = "low"|"medium"|"high"|"xhigh"`) without overwriting existing `~/.codex/config.toml`, and remind the user of `/model` for in-session switching and `codex --profile effort-high` / `codex -c model_reasoning_effort="high"` for launch-time switching.
   - **VS Code Extension**: Parse `contributes.commands` from the installed extension's `package.json`.
     - Only bind Command IDs that **actually exist** in `contributes.commands` (e.g. `chatgpt.openSidebar`, `chatgpt.addToThread`, plus any newly added model/reasoning commands if present in a newer release).
     - Back up `%APPDATA%\Code\User\keybindings.json` before editing.
   - **Codex Desktop (Windows Store)**: Do **not** alter `WindowsApps` ACLs unless the user explicitly asks and accepts update-wipe risks; report the detected version and explain the limitation clearly.

---

## 3. Post-Update Troubleshooting & Self-Healing Playbook

### A. Antigravity 2.0 hotkeys stopped working after an app update
1. **Symptom: Nothing happens on `Alt+Q` or `Alt+1~4`.**
   - Cause: App auto-update replaced `resources\app.asar`.
   - Fix: Close Antigravity and re-run `antigravity\patch_antigravity.ps1` (or `install.ps1 -Target Antigravity`).
   - Verify: Check that `dist/preload.js` inside `app.asar` contains `Antigravity Custom Hotkeys Injection Start` and its `integrity.hash` matches SHA-256 of the patched buffer.
2. **Symptom: `Alt+Q` opens the model list, but `Alt+1~4` fails to open the thinking submenu or shows `"Model row not found"` / `"Thinking submenu did not open"`.**
   - Cause: Antigravity updated UI labels, container roles, or submenu trigger events.
   - Self-healing steps:
     1. Inspect `dist/i18n/*.json` inside `app.asar` to check if localized tier labels (`Low`, `Medium`, `High`, `Extra High`, `低`, `中`, `高`, `極高`) changed.
     2. Check `TRAILING_TIER_RX`, `ANY_TIER_RX`, and `TIERS` inside `antigravity/patch_antigravity.ps1`.
     3. Check if the popup container selector (`[role='menu']`, `[role='listbox']`, `[data-radix-popper-content-wrapper]`, `[data-radix-menu-content]`) or hover trigger sequence (`pointerenter`/`pointerover`/`pointermove`/`mouseenter`/`mouseover` + `focus`/`ArrowRight`) changed in the new UI.
     4. Test the patched `app.asar` on a temporary copy first (verifying ASAR header parse, SHA-256 `integrity`, and `new vm.Script(preloadText)` syntax check) before replacing the live file.
3. **Symptom: Antigravity fails to start after patching.**
   - Immediate recovery: Run `antigravity\patch_antigravity.ps1 -Restore` to restore from `app.asar.pre-hotkeys.bak` (or `app.asar.bak`).

### B. OpenCode Desktop hotkeys stopped working after an update
1. Confirm `~/.config/opencode/opencode.json` still lists `"./desktop-variant-hotkeys"` inside `"plugins"`.
2. Confirm `~/.config/opencode/desktop-variant-hotkeys/package.json` still exports `"./gui-experimental": "./gui-experimental.cjs"`.
3. If OpenCode Desktop changed its experimental GUI API (`@opencode/plugin/gui`), inspect the installed `resources/app.asar` (read-only) for `gui-experimental`, `model.choose`, and `setVariant` to find any renamed method or export key, update `gui-experimental.cjs`, and restart OpenCode Desktop.

### C. OpenCode TUI hotkeys stopped working after an update
1. Confirm `~/.config/opencode/cli.json` contains `"keybinds": { "model.list": "alt+q" }` and `"plugins": ["./variant-hotkeys"]`.
2. Confirm `~/.config/opencode/variant-hotkeys/tui.ts` exports a `Plugin.define` from `@opencode/plugin/tui` using `context.keymap.layer` and `context.ui.model.variant.set`.
3. If a newer OpenCode TUI adds native `variant.set.*` keybinds in `cli.json`, migrate cleanly from the plugin to native `cli.json` bindings.
