<div align="center">

# Agent Thinking Hotkeys

單手快捷鍵（`Alt+Q` / `Alt+1~4`）快速切換 **Antigravity 2.0** 與 **OpenCode** 模型及思考深度，並提供 **OpenAI Codex** 實驗性 CLI Profiles 與 Skill 支援 — 免安裝外部巨集工具。

[![Windows CI](https://github.com/imAdog231/agent-thinking-hotkeys/actions/workflows/ci.yml/badge.svg)](https://github.com/imAdog231/agent-thinking-hotkeys/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![Platform: Windows PowerShell](https://img.shields.io/badge/Platform-Windows%20PowerShell-0078D6.svg)](https://github.com/imAdog231/agent-thinking-hotkeys)

[English](./README.md) · **繁體中文**

<br><br>

<img src="./assets/hotkey-map-zh.svg" alt="左手單手快捷鍵示意圖：Alt+Q 切換模型，Alt+1 至 Alt+4 切換四段思考深度" width="760">

</div>

---

## 快速安裝

**前置需求：** Windows PowerShell 5.1+（或 PowerShell 7+）與 Node.js v18+。

**方式 A — 下載已測試 Release 版本（推薦，先看再跑）**

前往 [Latest Release](https://github.com/imAdog231/agent-thinking-hotkeys/releases/latest) 下載 `Source code (zip)`，解壓審閱腳本後執行：

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

*（亦可透過 `git clone https://github.com/imAdog231/agent-thinking-hotkeys.git` 下載。）*

**方式 B — 一行遠端快速安裝**

```powershell
# 互動式安裝選單（自動於 %TEMP% 下載執行並於結束後清理）
irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1 | iex

# 鎖定特定 Release 版本執行（例如 v1.0.3）
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/v1.0.3/install.ps1))) -Ref v1.0.3

# 一行還原／移除全部設定
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All -Restore
```

---

## 預設快捷鍵

所有按鍵皆可透過 `-ModelKey` 與 `-Tier1Key` .. `-Tier4Key` 自訂。

| 快捷鍵 | 功能 |
| :--- | :--- |
| <kbd>Alt</kbd> + <kbd>Q</kbd> | 開啟／切換模型選單 |
| <kbd>Alt</kbd> + <kbd>1</kbd> | 切換思考深度至 **低（Low）** |
| <kbd>Alt</kbd> + <kbd>2</kbd> | 切換思考深度至 **中（Medium）** |
| <kbd>Alt</kbd> + <kbd>3</kbd> | 切換思考深度至 **高（High）** |
| <kbd>Alt</kbd> + <kbd>4</kbd> | 切換思考深度至 **極高（Extra High）** |

---

## 支援工具一覽

| 目標工具 | 狀態（實測版本） | 原生 `Alt+Q` / `Alt+1–4` 支援 | 實作機制 | 軟體更新後 |
| :--- | :--- | :--- | :--- | :--- |
| **Antigravity 2.0** | ✅ 已實測（`v2.37.0`–`v2.38.0`） | ✅ 支援 | ASAR Patch + Guard Hook | Hook 提醒重跑腳本 |
| **OpenCode Desktop** | ✅ 已實測（`V2`） | ✅ 支援 | 原生 GUI 外掛 | 自動保留 |
| **OpenCode TUI** | ✅ 已實測（`V2`） | ✅ 支援 | 原生 TUI 外掛 | 自動保留 |
| **OpenAI Codex** | 🧪 實驗性 | CLI Profiles + `/model` + Skill | TOML + Skill | 自動保留 |

<details>
<summary><strong>底層實作細節（點擊展開）</strong></summary>

<br>

- **Antigravity 2.0 Desktop（`antigravity/patch_antigravity.ps1`）**
  - Antigravity 2.0 為獨立 Electron 桌面應用（非 VS Code 版 IDE），不讀取 `keybindings.json`。
  - 以純 Node.js 解析並修補 `resources\app.asar` 內的 `dist/preload.js`，重新計算 Electron 所需的 SHA-256 `integrity` 雜湊，且具備冪等性。
  - <kbd>Alt</kbd> + <kbd>Q</kbd> 點擊底部模型按鈕；<kbd>Alt</kbd> + <kbd>1</kbd>–<kbd>4</kbd> 先讀取目前模型名稱、開啟第一層模型選單，對該模型列派發滑鼠懸停事件（`pointerenter` / `pointerover` / `pointermove` / `mouseenter` / `mouseover`，並含 Radix `focus` + `ArrowRight` 備援）展開第二層思考深度子選單後精準點擊對應檔位（`Low / 低`、`Medium / 中`、`High / 高`、`Extra High / 極高`）。
  - 若已有第三方建立的 `app.asar.bak`，會保留原檔不覆蓋並另存 `app.asar.pre-hotkeys.bak`；寫入前會執行獨佔鎖檔預檢，避免背景行程鎖定時損毀原檔。
  - 自動安裝 `thinking-hotkeys-guard` Antigravity 外掛（`~/.gemini/config/plugins/thinking-hotkeys-guard`），透過 `SessionStart` Hook 唯讀檢查 `app.asar`；若 Antigravity 自動更新覆蓋了補丁，Agent 會在對話開頭提醒你重跑（執行 `-Restore` 時會一併乾淨移除）。

- **OpenCode Desktop（`opencode/desktop/`）**
  - 採用 OpenCode 原生本機實驗性 GUI 外掛（`@opencode/plugin/gui`，匯出 `./gui-experimental`），安裝於 `~/.config/opencode/desktop-variant-hotkeys/gui-experimental.cjs` 並註冊於 `~/.config/opencode/opencode.json`，**完全不需修改 `app.asar`**。
  - 綁定 `model-picker`（`ctx.commands.run("model.choose")`）與 `reasoning.low` / `medium` / `high` / `xhigh`（`ctx.screen.current()?.composer?.setVariant(variant)`）。
  - 合併設定檔具備 JSONC 容錯（支援 UTF-8 BOM、`//`、`/* */` 註解與尾隨逗號）。

- **OpenCode TUI（`opencode/tui/`）**
  - 安裝 `~/.config/opencode/variant-hotkeys/tui.ts`（`@opencode/plugin/tui`，呼叫 `context.ui.model.variant.set("low"|"medium"|"high"|"xhigh")`），並以 JSONC 安全合併 `keybinds["model.list"]` 與 `plugins` 至 `~/.config/opencode/cli.json`。

- **OpenAI Codex（`codex/`）— 實驗性（尚未於本機實測）**
  - 不捏造任何不存在的內部指令或 Command ID。
  - 於 `~/.codex/` 安裝 4 份獨立 Profile 疊加檔（`effort-low.config.toml` .. `effort-xhigh.config.toml`，透過 `codex --profile effort-high` 使用，不覆寫既有 `config.toml`）、提供經確認的 VS Code 指令範本（`chatgpt.openSidebar`、`chatgpt.addToThread`），並安裝 `skills/thinking-hotkeys/SKILL.md` 至 `~/.agents/skills/thinking-hotkeys/SKILL.md` 供 Codex Agent 自主偵測版本與適配。
  - 於 Codex CLI 互動會話中，可直接輸入 `/model` 切換模型與推理強度。

</details>

---

## 進階用法

### 遠端帶參數執行

在 PowerShell 中替遠端腳本帶入參數，請使用 `& ([scriptblock]::Create((irm ...)))`：

```powershell
# 指定單一目標（Antigravity | OpenCodeDesktop | OpenCodeTUI | Codex | All）
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity

# 遠端自訂快捷鍵
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All -ModelKey "alt+m" -Tier1Key "alt+1" -Tier2Key "alt+2" -Tier3Key "alt+3" -Tier4Key "alt+4"

# 還原單一目標
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity -Restore
```

### 下載專案與本機執行

```powershell
git clone https://github.com/imAdog231/agent-thinking-hotkeys.git
cd agent-thinking-hotkeys
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

<details>
<summary><strong>專案目錄結構（點擊展開）</strong></summary>

```text
agent-thinking-hotkeys/
├── LICENSE                                 # MIT License
├── README.md                               # 英文說明文件
├── README.zh-TW.md                         # 繁體中文說明文件
├── install.ps1                             # 統一安裝／還原入口
├── antigravity/
│   └── patch_antigravity.ps1               # Antigravity 2.0 純 Node.js ASAR 修補腳本
├── assets/
│   ├── hotkey-map.svg                      # 英文版左手快捷鍵示意圖
│   └── hotkey-map-zh.svg                   # 繁體中文版左手快捷鍵示意圖
├── opencode/
│   ├── desktop/                            # 原生 @opencode/plugin/gui 外掛與安裝腳本
│   └── tui/                                # 原生 @opencode/plugin/tui 外掛與安裝腳本
├── codex/                                  # [實驗性] CLI Profiles、VS Code 範本與安裝腳本
└── skills/
    └── thinking-hotkeys/
        └── SKILL.md                        # 跨工具 Agent Skill（更新後自癒與 Codex 適配）
```

</details>

---

## 軟體更新後重新套用

- **Antigravity 2.0**：自動更新會覆寫 `resources\app.asar`，更新後重跑一次即可（具備冪等性，不會重複堆疊）：
  ```powershell
  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity
  ```
- **OpenCode Desktop / TUI**：外掛位於 `~/.config/opencode/`，一般更新不需重裝。若主版本異動實驗性 GUI API，可交由 Agent 讀取 [SKILL.md](./skills/thinking-hotkeys/SKILL.md) 協助修復。
- **Codex**：執行 `-InstallSkillOnly`（或 `-Target Codex`）安裝至 `~/.agents/skills/thinking-hotkeys/SKILL.md` 後，Codex 會自動載入此 Skill。

---

## 免責聲明與授權

1. **Antigravity 2.0** 會修改本機 Electron `resources\app.asar`，請保留自動備份檔，隨時可透過 `-Restore` 還原。
2. **OpenCode Desktop** 使用官方實驗性 `./gui-experimental` 介面，未來主版本可能調整。
3. **OpenAI Codex** 支援標註為**實驗性且尚未於本機實測**，絕不捏造不存在的 Command ID。
4. 本專案與 Google、OpenCode、OpenAI 無官方隸屬關係，採用 [MIT License](./LICENSE) 開源授權（Copyright © 2026 imAdog231）。
