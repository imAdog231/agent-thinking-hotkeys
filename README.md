English | [繁體中文](./README.zh-TW.md)

# Agent Thinking Hotkeys

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![Platform: Windows PowerShell](https://img.shields.io/badge/Platform-Windows%20PowerShell-0078D6.svg)](https://github.com/imAdog231/agent-thinking-hotkeys)

Unified keyboard shortcuts for switching models and thinking/reasoning effort tiers across **Antigravity 2.0**, **OpenCode (Desktop & TUI)**, and **OpenAI Codex** — without external macro tools like AutoHotkey.

- GitHub Repository: [https://github.com/imAdog231/agent-thinking-hotkeys](https://github.com/imAdog231/agent-thinking-hotkeys)

---

## Default Keybindings

All bindings can be customized via `install.ps1` parameters (`-ModelKey`, `-Tier1Key` .. `-Tier4Key`).

| Action | Default Hotkey | Antigravity 2.0 | OpenCode Desktop | OpenCode TUI | Codex (Experimental) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Model Selector** | `Alt + Q` | Clicks bottom model button | `model.choose` command | `cli.json` `model.list` | CLI `/model` · VS Code `chatgpt.openSidebar` |
| **Thinking: Low** | `Alt + 1` | Opens 2-level hover submenu -> `Low` | `composer.setVariant("low")` | `variant.set("low")` | `codex --profile effort-low` |
| **Thinking: Medium** | `Alt + 2` | Opens 2-level hover submenu -> `Medium` | `composer.setVariant("medium")` | `variant.set("medium")` | `codex --profile effort-medium` |
| **Thinking: High** | `Alt + 3` | Opens 2-level hover submenu -> `High` | `composer.setVariant("high")` | `variant.set("high")` | `codex --profile effort-high` |
| **Thinking: Extra High** | `Alt + 4` | Opens 2-level hover submenu -> `Extra High` | `composer.setVariant("xhigh")` | `variant.set("xhigh")` | `codex --profile effort-xhigh` |

---

## Support Matrix

| Target | Status | Mechanism | Survives App Updates? |
| :--- | :--- | :--- | :--- |
| **Antigravity 2.0 Desktop** | Verified | Pure Node.js ASAR patch into `dist/preload.js` with SHA-256 `integrity` recalculation & 2-level hover submenu automation | Re-run script after updates |
| **OpenCode Desktop** | Verified | Native local GUI plugin `~/.config/opencode/desktop-variant-hotkeys/gui-experimental.cjs` (no `app.asar` patching) | Yes (unless experimental GUI API changes) |
| **OpenCode TUI (CLI)** | Verified | Native local TUI plugin `~/.config/opencode/variant-hotkeys/tui.ts` + `~/.config/opencode/cli.json` | Yes |
| **OpenAI Codex** | **Experimental (Not tested locally)** | CLI profile overlay files `~/.codex/effort-*.config.toml` + VS Code example + cross-tool `SKILL.md` for agent auto-adaptation | Yes (never overwrites existing `config.toml`) |

---

## Quick Start (Windows PowerShell)

**Prerequisites**: Windows PowerShell 5.1+ (or PowerShell 7+) and Node.js v18+ (`node` in `PATH`).

### One-Line Remote Install (Interactive Menu)

Downloads the repository archive to `%TEMP%`, launches the interactive installer, and cleans up automatically:

```powershell
irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1 | iex
```

### One-Line Remote Install with Parameters

In PowerShell, pass arguments to a remote script using `[scriptblock]::Create(...)` (do **not** append flags after `iex`):

```powershell
# Install a specific target or all targets
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All

# Customize hotkeys remotely
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All -ModelKey "alt+m" -Tier1Key "alt+1" -Tier2Key "alt+2" -Tier3Key "alt+3" -Tier4Key "alt+4"
```

### Clone & Run Locally

```powershell
git clone https://github.com/imAdog231/agent-thinking-hotkeys.git
cd agent-thinking-hotkeys

# Interactive menu
powershell -ExecutionPolicy Bypass -File .\install.ps1

# Direct CLI install
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Antigravity
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target OpenCodeDesktop
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target OpenCodeTUI
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Codex
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target All
```

---

## Repository Layout

```text
agent-thinking-hotkeys/
├── LICENSE                                 # MIT License
├── README.md                               # English documentation
├── README.zh-TW.md                         # Traditional Chinese documentation
├── install.ps1                             # Unified installer/restorer (remote bootstrap, interactive menu, CLI flags)
├── antigravity/
│   └── patch_antigravity.ps1               # Antigravity 2.0 pure Node.js ASAR patcher & restorer
├── opencode/
│   ├── desktop/
│   │   ├── package.json                    # ./gui-experimental plugin manifest
│   │   ├── gui-experimental.cjs            # @opencode/plugin/gui desktop hotkeys plugin
│   │   └── install_opencode_desktop.ps1    # Desktop plugin installer & JSONC-safe opencode.json merger
│   └── tui/
│       ├── package.json                    # ./tui plugin manifest
│       ├── variant-hotkeys.ts              # @opencode/plugin/tui terminal hotkeys plugin
│       ├── cli.json.example                # cli.json merge example
│       └── install_opencode_tui.ps1        # TUI plugin installer & JSONC-safe cli.json merger
├── codex/                                  # [Experimental / Not tested locally]
│   ├── README.md                           # Codex CLI / VS Code / Desktop notes
│   ├── install_codex.ps1                   # Installs profile overlays & ~/.agents/skills/thinking-hotkeys/SKILL.md
│   ├── vscode-keybindings.example.json     # Verified VS Code keybindings example
│   └── profiles/
│       ├── effort-low.config.toml
│       ├── effort-medium.config.toml
│       ├── effort-high.config.toml
│       └── effort-xhigh.config.toml
└── skills/
    └── thinking-hotkeys/
        └── SKILL.md                        # Cross-tool Agent Skill (post-update troubleshooting & Codex self-adaptation)
```

---

## Restore & Uninstall

### Remote One-Line Restore

```powershell
# Restore a single target
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity -Restore

# Restore all targets
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All -Restore
```

### Local Restore

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Antigravity -Restore
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target OpenCodeDesktop -Restore
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target OpenCodeTUI -Restore
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Codex -Restore
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target All -Restore
```

- **Antigravity Backup Protection**: If `app.asar.bak` already exists (for example, created by an existing localization or context-meter patch), the patcher preserves `app.asar.bak` untouched and stores its own backup in `app.asar.pre-hotkeys.bak`. Running `-Restore` restores `app.asar.pre-hotkeys.bak` first if present.
- **File-Lock Safety**: Before touching `app.asar`, the patcher verifies exclusive write access so an active `Antigravity.exe` handle will abort cleanly without corrupting the archive.

---

## Re-applying After Software Updates

- **Antigravity 2.0**: Auto-updates overwrite `resources\app.asar`. Re-run the idempotent patcher after updating:
  ```powershell
  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity
  ```
- **OpenCode Desktop / TUI**: Plugins live under `~/.config/opencode/` and normally survive updates. If a major update renames the experimental GUI API, point your agent at `skills/thinking-hotkeys/SKILL.md` for guided self-healing.
- **Codex**: Install the included skill to `~/.agents/skills/thinking-hotkeys/SKILL.md` (`-InstallSkillOnly` or `-Target Codex`) so Codex agents can inspect your installed Codex version and apply supported bindings automatically.

---

## Disclaimer

1. **Antigravity 2.0** patching modifies the local Electron `resources\app.asar` bundle using an unofficial DOM listener injection. Always close Antigravity before patching and keep backups intact; use `-Restore` anytime to revert.
2. **OpenCode Desktop** relies on the official experimental `./gui-experimental` plugin entrypoint, whose API surface may evolve across major versions.
3. **OpenAI Codex** support is **experimental and has not been tested locally**. No undocumented or fabricated Command IDs are used; only verified `config.toml` profile overlays, documented VS Code extension commands, and a version-aware `SKILL.md` are provided.
4. This project is not affiliated with Google, OpenCode, or OpenAI. Use at your own risk.

---

## License

Licensed under the [MIT License](./LICENSE) (Copyright © 2026 imAdog231).
