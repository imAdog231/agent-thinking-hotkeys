<div align="center">

# Agent Thinking Hotkeys

One-hand keyboard shortcuts (`Alt+Q` / `Alt+1~4`) to switch models and reasoning effort in **Antigravity 2.0** & **OpenCode**, plus experimental CLI profile & skill support for **OpenAI Codex** — no external macro tools required.

[![Windows CI](https://github.com/imAdog231/agent-thinking-hotkeys/actions/workflows/ci.yml/badge.svg)](https://github.com/imAdog231/agent-thinking-hotkeys/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![Platform: Windows PowerShell](https://img.shields.io/badge/Platform-Windows%20PowerShell-0078D6.svg)](https://github.com/imAdog231/agent-thinking-hotkeys)

**English** · [繁體中文](./README.zh-TW.md)

<br><br>

<img src="./assets/hotkey-map.svg" alt="Left-hand one-hand hotkeys map: Alt+Q for Model Picker, Alt+1 to Alt+4 for Thinking Depth" width="760">

</div>

---

## Quick Install

**Prerequisites:** Windows PowerShell 5.1+ (or PowerShell 7+) and Node.js v18+.

**Option A — Download Tested Release (Recommended)**

Download `Source code (zip)` from the [Latest Release](https://github.com/imAdog231/agent-thinking-hotkeys/releases/latest), extract, inspect the scripts, and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

*(Or clone via `git clone https://github.com/imAdog231/agent-thinking-hotkeys.git`.)*

**Option B — Fast One-Line Remote Install**

```powershell
# Interactive install menu from main (downloads to %TEMP% and cleans up automatically)
irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1 | iex

# Pin a specific tested release tag (e.g. v1.0.3)
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/v1.0.3/install.ps1))) -Ref v1.0.3

# One-line restore / uninstall all targets
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All -Restore
```

---

## Default Hotkeys

All bindings can be customized via `-ModelKey` and `-Tier1Key` .. `-Tier4Key`.

| Hotkey | Action |
| :--- | :--- |
| <kbd>Alt</kbd> + <kbd>Q</kbd> | Open / toggle model selector |
| <kbd>Alt</kbd> + <kbd>1</kbd> | Switch thinking depth to **Low** |
| <kbd>Alt</kbd> + <kbd>2</kbd> | Switch thinking depth to **Medium** |
| <kbd>Alt</kbd> + <kbd>3</kbd> | Switch thinking depth to **High** |
| <kbd>Alt</kbd> + <kbd>4</kbd> | Switch thinking depth to **Extra High** |

---

## Supported Tools

| Tool | Status (Tested Version) | Native `Alt+Q` / `Alt+1-4` | Mechanism | After Update |
| :--- | :--- | :--- | :--- | :--- |
| **Antigravity 2.0** | ✅ Verified (`v2.37.0`–`v2.38.0`) | ✅ Yes | ASAR Patch + Guard Hook | Guard Hook reminds to re-run |
| **OpenCode Desktop** | ✅ Verified (`V2`) | ✅ Yes | Native GUI Plugin | Persists |
| **OpenCode TUI** | ✅ Verified (`V2`) | ✅ Yes | Native TUI Plugin | Persists |
| **OpenAI Codex** | 🧪 Experimental | CLI Profiles + `/model` + Skill | TOML + Skill | Persists |

<details>
<summary><strong>How it works under the hood</strong></summary>

<br>

- **Antigravity 2.0 Desktop (`antigravity/patch_antigravity.ps1`)**
  - Antigravity 2.0 is a standalone Electron desktop app (not VS Code IDE) with no `keybindings.json`.
  - Pure Node.js ASAR patcher injects an idempotent `keydown` listener into `dist/preload.js` and recalculates Electron's SHA-256 `integrity` block.
  - <kbd>Alt</kbd> + <kbd>Q</kbd> clicks the bottom model button; <kbd>Alt</kbd> + <kbd>1</kbd>–<kbd>4</kbd> reads the active model name, opens the Level 1 model list, dispatches hover events (`pointerenter` / `pointerover` / `pointermove` / `mouseenter` / `mouseover` + Radix `focus` + `ArrowRight` fallback) on the active model row, and clicks the matching Level 2 thinking depth option (`Low` / `Medium` / `High` / `Extra High`).
  - Preserves any existing `app.asar.bak` (stores its own backup in `app.asar.pre-hotkeys.bak`) and checks exclusive file locks before writing.
  - Automatically installs the `thinking-hotkeys-guard` Antigravity plugin (`~/.gemini/config/plugins/thinking-hotkeys-guard`) with a `SessionStart` hook that checks `app.asar` read-only and has the agent remind you if an Antigravity update overwrote the patch (cleanly removed on `-Restore`).

- **OpenCode Desktop (`opencode/desktop/`)**
  - Uses OpenCode's native local experimental GUI plugin (`@opencode/plugin/gui`, exported via `./gui-experimental`) installed at `~/.config/opencode/desktop-variant-hotkeys/gui-experimental.cjs` and registered in `~/.config/opencode/opencode.json` — **no `app.asar` patching required**.
  - Binds `model-picker` (`ctx.commands.run("model.choose")`) and `reasoning.low` / `medium` / `high` / `xhigh` (`ctx.screen.current()?.composer?.setVariant(variant)`).
  - JSONC-safe config merger (supports UTF-8 BOM, `//`, `/* */` comments, and trailing commas).

- **OpenCode TUI (`opencode/tui/`)**
  - Installs `~/.config/opencode/variant-hotkeys/tui.ts` (`@opencode/plugin/tui` using `context.ui.model.variant.set("low"|"medium"|"high"|"xhigh")`) and merges `keybinds["model.list"]` + `plugins` into `~/.config/opencode/cli.json` (JSONC-safe).

- **OpenAI Codex (`codex/`) — Experimental (Not tested locally)**
  - No undocumented or fabricated Command IDs are used.
  - Installs non-destructive CLI profile overlays (`~/.codex/effort-low.config.toml` .. `effort-xhigh.config.toml`) for `codex --profile effort-high`, provides a verified VS Code keybindings example (`chatgpt.openSidebar`, `chatgpt.addToThread`), and installs `skills/thinking-hotkeys/SKILL.md` to `~/.agents/skills/thinking-hotkeys/SKILL.md` so Codex agents can auto-detect your version and adapt.
  - Inside an active Codex CLI session, use `/model` to switch models and reasoning effort interactively.

</details>

---

## Advanced Usage

### Remote Install with Flags

Pass parameters to a remote PowerShell script with `[scriptblock]::Create(...)`:

```powershell
# Install a specific target (Antigravity | OpenCodeDesktop | OpenCodeTUI | Codex | All)
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity

# Customize hotkeys remotely
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All -ModelKey "alt+m" -Tier1Key "alt+1" -Tier2Key "alt+2" -Tier3Key "alt+3" -Tier4Key "alt+4"

# Restore a single target
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity -Restore
```

### Clone & Run Locally

```powershell
git clone https://github.com/imAdog231/agent-thinking-hotkeys.git
cd agent-thinking-hotkeys
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

<details>
<summary><strong>Repository layout</strong></summary>

```text
agent-thinking-hotkeys/
├── LICENSE                                 # MIT License
├── README.md                               # English documentation
├── README.zh-TW.md                         # Traditional Chinese documentation
├── install.ps1                             # Unified installer / restorer
├── antigravity/
│   └── patch_antigravity.ps1               # Antigravity 2.0 pure Node.js ASAR patcher
├── assets/
│   ├── hotkey-map.svg                      # English left-hand hotkey diagram
│   └── hotkey-map-zh.svg                   # Traditional Chinese left-hand hotkey diagram
├── opencode/
│   ├── desktop/                            # Native @opencode/plugin/gui plugin & installer
│   └── tui/                                # Native @opencode/plugin/tui plugin & installer
├── codex/                                  # [Experimental] CLI profiles, VS Code example & installer
└── skills/
    └── thinking-hotkeys/
        └── SKILL.md                        # Cross-tool Agent Skill for post-update self-healing
```

</details>

---

## After Software Updates

- **Antigravity 2.0**: Auto-updates overwrite `resources\app.asar`. Re-run the idempotent patcher after updating:
  ```powershell
  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity
  ```
- **OpenCode Desktop / TUI**: Plugins live in `~/.config/opencode/` and normally persist across updates. If a major release changes the experimental GUI API, point your agent at [SKILL.md](./skills/thinking-hotkeys/SKILL.md) to diagnose and repair.
- **Codex**: Run with `-InstallSkillOnly` (or `-Target Codex`) so Codex discovers `~/.agents/skills/thinking-hotkeys/SKILL.md` automatically.

---

## Disclaimer & License

1. **Antigravity 2.0** patching modifies your local Electron `resources\app.asar`. Keep the automatic backup intact and use `-Restore` anytime to revert.
2. **OpenCode Desktop** uses the official experimental `./gui-experimental` plugin interface, which may evolve in future releases.
3. **OpenAI Codex** support is **experimental and untested locally**; no fabricated Command IDs are used.
4. This project is not affiliated with Google, OpenCode, or OpenAI. Licensed under the [MIT License](./LICENSE) (Copyright © 2026 imAdog231).
