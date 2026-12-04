# Codex Support (Experimental / Not Tested Locally)

> **Status:** Experimental — **not tested locally** (the author's machine does not have Codex installed). No undocumented or fabricated Command IDs are used.

## Current Codex Surfaces & Reasoning Effort Architecture

| Surface | Reasoning Effort Mechanism | Native Direct Effort Hotkeys (`Alt+1~4`)? | Recommended Approach |
| :--- | :--- | :--- | :--- |
| **Codex CLI** | `~/.codex/config.toml` (`model_reasoning_effort`), per-profile overlay files `~/.codex/<name>.config.toml` (`codex --profile <name>`), one-off `-c model_reasoning_effort="high"`, and in-session `/model` picker | No native single-key tier hotkeys yet | Install the 4 profile overlays (`effort-low` .. `effort-xhigh`) + `/model` inside active sessions |
| **Codex VS Code Extension** | Composer UI model & reasoning effort picker | No official standalone effort Command ID yet | Bind real commands (`chatgpt.openSidebar`, `chatgpt.addToThread`) via `vscode-keybindings.example.json` |
| **Codex Desktop (Windows Store)** | Electron app packaged under protected `C:\Program Files\WindowsApps\OpenAI.Codex_<version>_x64__2p2nqsd0c76g0\app\resources\app.asar` | No native single-key tier hotkeys yet | Do **not** blindly modify `WindowsApps` (TrustedInstaller-protected & wiped on Store updates); use the included `SKILL.md` for version-aware inspection |

## Included Files

- `profiles/effort-low.config.toml` — `model_reasoning_effort = "low"`
- `profiles/effort-medium.config.toml` — `model_reasoning_effort = "medium"`
- `profiles/effort-high.config.toml` — `model_reasoning_effort = "high"`
- `profiles/effort-xhigh.config.toml` — `model_reasoning_effort = "xhigh"`
- `vscode-keybindings.example.json` — Verified VS Code keybindings example (`chatgpt.openSidebar`, `chatgpt.addToThread`)
- `install_codex.ps1` — Copies the 4 profile overlays to `~/.codex/` (leaving existing `config.toml` untouched) and installs `skills/thinking-hotkeys/SKILL.md` to `~/.agents/skills/thinking-hotkeys/SKILL.md`.

## Using with Codex Agent Self-Adaptation

After running `install_codex.ps1`, invoke the `thinking-hotkeys` skill inside Codex (Codex discovers `~/.agents/skills/thinking-hotkeys/SKILL.md` automatically) so the Codex agent inspects your exact installed Codex CLI / Extension / Desktop version and checks whether newer builds expose native keymap options or effort commands.

## Repository

Part of [agent-thinking-hotkeys](https://github.com/imAdog231/agent-thinking-hotkeys) ([English README](../README.md) | [繁體中文 README](../README.zh-TW.md)).

To install directly via PowerShell:

```powershell
# Remote one-liner
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Codex

# Or from a local clone
git clone https://github.com/imAdog231/agent-thinking-hotkeys.git
cd agent-thinking-hotkeys
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Codex
```
