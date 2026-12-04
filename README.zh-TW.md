[English](./README.md) | 繁體中文

# Agent Thinking Hotkeys

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![Platform: Windows PowerShell](https://img.shields.io/badge/Platform-Windows%20PowerShell-0078D6.svg)](https://github.com/imAdog231/agent-thinking-hotkeys)

統一為主流 AI 開發代理（**Antigravity 2.0**、**OpenCode Desktop / TUI**、**OpenAI Codex**）加上一致的「切換模型」與「切換思考深度（Thinking / Reasoning Effort）」快捷鍵，無須安裝 AutoHotkey 等外部巨集工具。

- GitHub 倉庫：[https://github.com/imAdog231/agent-thinking-hotkeys](https://github.com/imAdog231/agent-thinking-hotkeys)

---

## 快捷鍵對照表

所有按鍵皆可透過 `install.ps1` 參數自訂（`-ModelKey`、`-Tier1Key` .. `-Tier4Key`）。

| 功能 | 預設快捷鍵 | Antigravity 2.0 | OpenCode Desktop | OpenCode TUI | Codex（實驗性） |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **切換模型** | `Alt + Q` | 點擊底部模型按鈕 | `model.choose` 指令 | `cli.json` `model.list` | CLI `/model` · VS Code `chatgpt.openSidebar` |
| **思考深度：低（Low）** | `Alt + 1` | 展開兩層 hover 子選單點選 `Low / 低` | `composer.setVariant("low")` | `variant.set("low")` | `codex --profile effort-low` |
| **思考深度：中（Medium）** | `Alt + 2` | 展開兩層 hover 子選單點選 `Medium / 中` | `composer.setVariant("medium")` | `variant.set("medium")` | `codex --profile effort-medium` |
| **思考深度：高（High）** | `Alt + 3` | 展開兩層 hover 子選單點選 `High / 高` | `composer.setVariant("high")` | `variant.set("high")` | `codex --profile effort-high` |
| **思考深度：極高（Extra High）** | `Alt + 4` | 展開兩層 hover 子選單點選 `Extra High / 極高` | `composer.setVariant("xhigh")` | `variant.set("xhigh")` | `codex --profile effort-xhigh` |

---

## 支援狀態表

| 目標工具 | 狀態 | 實作方式 | 跨版本更新保留？ |
| :--- | :--- | :--- | :--- |
| **Antigravity 2.0 Desktop** | 已實測通過 | 純 Node.js 修補 `resources\app.asar` 內 `dist/preload.js`，重算 SHA-256 `integrity` 並支援兩層 hover 子選單 | 軟體更新後需重跑一次腳本 |
| **OpenCode Desktop** | 已實測通過 | 原生本機 GUI 外掛 `~/.config/opencode/desktop-variant-hotkeys/gui-experimental.cjs`（免改 `app.asar`） | 是（除非實驗性 GUI API 異動） |
| **OpenCode TUI (CLI)** | 已實測通過 | 原生本機 TUI 外掛 `~/.config/opencode/variant-hotkeys/tui.ts` + `~/.config/opencode/cli.json` | 是 |
| **OpenAI Codex** | **實驗性（尚未於本機實測）** | CLI 獨立 Profile 疊加檔 `~/.codex/effort-*.config.toml` + VS Code 範本 + 跨工具 `SKILL.md` 自動偵測適配 | 是（不覆寫現有 `config.toml`） |

---

## 快速安裝（Windows PowerShell）

**前置需求**：Windows PowerShell 5.1+（或 PowerShell 7+）與 Node.js v18+（`node` 在 `PATH` 中）。

### 一行遠端安裝（互動式選單）

直接於 PowerShell 執行，腳本會自動下載專案壓縮包至 `%TEMP%` 執行並於結束後清理暫存檔：

```powershell
irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1 | iex
```

### 遠端安裝並指定參數

在 PowerShell 中替遠端腳本帶入參數時，請使用 `& ([scriptblock]::Create((irm ...)))` 語法（請**勿**直接寫 `irm ... | iex -Restore`，PowerShell 會把參數誤傳給 `iex`）：

```powershell
# 指定單一目標或全部目標
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All

# 遠端自訂快捷鍵
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All -ModelKey "alt+m" -Tier1Key "alt+1" -Tier2Key "alt+2" -Tier3Key "alt+3" -Tier4Key "alt+4"
```

### 下載專案與本機執行

```powershell
git clone https://github.com/imAdog231/agent-thinking-hotkeys.git
cd agent-thinking-hotkeys

# 互動式選單
powershell -ExecutionPolicy Bypass -File .\install.ps1

# 指定目標安裝
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Antigravity
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target OpenCodeDesktop
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target OpenCodeTUI
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Codex
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target All
```

---

## 專案架構

```text
agent-thinking-hotkeys/
├── LICENSE                                 # MIT License
├── README.md                               # 英文說明文件
├── README.zh-TW.md                         # 繁體中文說明文件
├── install.ps1                             # 統一安裝／還原入口（支援遠端一行安裝、互動選單與 CLI 參數）
├── antigravity/
│   └── patch_antigravity.ps1               # Antigravity 2.0 純 Node.js ASAR 修補與還原腳本
├── opencode/
│   ├── desktop/
│   │   ├── package.json                    # ./gui-experimental 外掛宣告
│   │   ├── gui-experimental.cjs            # @opencode/plugin/gui 桌面版快捷鍵外掛
│   │   └── install_opencode_desktop.ps1    # 桌面版外掛安裝與 JSONC 容錯 opencode.json 合併／還原腳本
│   └── tui/
│       ├── package.json                    # ./tui 外掛宣告
│       ├── variant-hotkeys.ts              # @opencode/plugin/tui 終端機快捷鍵外掛
│       ├── cli.json.example                # cli.json 合併範例
│       └── install_opencode_tui.ps1        # TUI 外掛安裝與 JSONC 容錯 cli.json 合併／還原腳本
├── codex/                                  # [實驗性／尚未於本機實測]
│   ├── README.md                           # Codex CLI / VS Code / Desktop 架構說明
│   ├── install_codex.ps1                   # 安裝 profile 疊加檔與 ~/.agents/skills/thinking-hotkeys/SKILL.md
│   ├── vscode-keybindings.example.json     # VS Code 既有合法指令綁定範例
│   └── profiles/
│       ├── effort-low.config.toml
│       ├── effort-medium.config.toml
│       ├── effort-high.config.toml
│       └── effort-xhigh.config.toml
└── skills/
    └── thinking-hotkeys/
        └── SKILL.md                        # 跨工具標準 Agent Skill（含更新後自動排查與 Codex 偵測流程）
```

---

## 還原與移除

### 一行遠端還原

```powershell
# 還原單一目標
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity -Restore

# 還原全部目標
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All -Restore
```

### 本機還原

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Antigravity -Restore
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target OpenCodeDesktop -Restore
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target OpenCodeTUI -Restore
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Codex -Restore
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target All -Restore
```

- **Antigravity 備份保護機制**：若原本目錄已經存在 `app.asar.bak`（例如你先套用過其他中文化或監控外掛），腳本會**保留原本的 `app.asar.bak` 不覆蓋**，改另存一份 `app.asar.pre-hotkeys.bak`，還原時優先還原至套用快捷鍵前的狀態。
- **鎖檔安全檢查**：寫入或還原 `app.asar` 前會先檢查獨佔寫入鎖定；若背景仍有行程鎖住檔案，會安全中止並提示，絕不損毀原檔。

---

## 軟體更新後重新套用

- **Antigravity 2.0**：每次 Antigravity 自動更新會覆寫 `resources\app.asar`。更新完成後只需重跑一次（腳本具備冪等性，不會重複堆疊注入區塊）：
  ```powershell
  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity
  ```
- **OpenCode Desktop / TUI**：外掛與設定位於 `~/.config/opencode/`，一般更新後不需重裝。若主版本更新導致實驗性 GUI API 變動，可交由 Agent 讀取 `skills/thinking-hotkeys/SKILL.md` 自動排查修復。
- **Codex**：將 `skills/thinking-hotkeys/SKILL.md` 安裝到 `~/.agents/skills/thinking-hotkeys/SKILL.md` 後（`-InstallSkillOnly` 或 `-Target Codex`），可直接請 Codex 內的 Agent 偵測你本機的 Codex 版本並自動套用或調整設定。

---

## 免責聲明

1. **Antigravity 2.0** 修補方式會修改本機安裝目錄下的 Electron `resources\app.asar`，屬於非官方前端 DOM 注入方案；請確保執行前關閉 Antigravity 並保留自動建立的備份檔，若未來 UI 改版導致按鈕選擇器失效，可隨時以 `-Restore` 還原或依 `SKILL.md` 更新選擇器。
2. **OpenCode Desktop** 使用的是官方標記為實驗性的 `./gui-experimental` 外掛介面，未來版本介面可能調整。
3. **OpenAI Codex** 支援目前標註為**實驗性且尚未於本機實測**；本專案不捏造任何不存在的 Command ID，僅提供經確認的 `config.toml` Profile 疊加檔、VS Code 既有指令範例與可讓 Codex Agent 自主偵測適配的 `SKILL.md`。
4. 本專案與 Google、OpenCode、OpenAI 無任何官方隸屬關係，使用風險由使用者自行承擔。

---

## 授權條款

本專案採用 [MIT License](./LICENSE) 開源授權（Copyright © 2026 imAdog231）。
