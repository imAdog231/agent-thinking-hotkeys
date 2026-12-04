<#
.SYNOPSIS
  Install or restore the OpenCode TUI (CLI) variant hotkeys plugin and cli.json keybinds.

.DESCRIPTION
  Installs the local TUI plugin (@opencode/plugin/tui) into:
    $env:USERPROFILE\.config\opencode\variant-hotkeys\tui.ts
  and merges keybinds ("model.list") and plugins ("./variant-hotkeys") into:
    $env:USERPROFILE\.config\opencode\cli.json

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\opencode\tui\install_opencode_tui.ps1
  powershell -ExecutionPolicy Bypass -File .\opencode\tui\install_opencode_tui.ps1 -Restore
#>
param(
    [string]$ConfigDir = (Join-Path $env:USERPROFILE ".config\opencode"),
    [string]$ModelKey = "alt+q",
    [string]$Tier1Key = "alt+1",
    [string]$Tier2Key = "alt+2",
    [string]$Tier3Key = "alt+3",
    [string]$Tier4Key = "alt+4",
    [switch]$Restore
)

$ErrorActionPreference = "Stop"

Write-Host "=== OpenCode TUI Hotkeys Plugin Installer ===" -ForegroundColor Cyan

$nodeCmd = Get-Command node -ErrorAction SilentlyContinue
if (-not $nodeCmd) {
    throw "Node.js ('node') was not found in PATH. Please install Node.js first."
}

$pluginDir = Join-Path $ConfigDir "variant-hotkeys"
$cliJsonPath = Join-Path $ConfigDir "cli.json"
$backupPath = "$cliJsonPath.bak-before-tui-hotkeys"
$statePath = Join-Path $pluginDir "restore-state.json"
$pluginEntry = "./variant-hotkeys"

$jsoncHelper = @'
function parseJsonc(raw) {
  const src = String(raw || "").replace(/^\uFEFF/, "");
  let stripped = "";
  let inStr = false;
  let esc = false;
  let i = 0;
  while (i < src.length) {
    const ch = src[i];
    const next = src[i + 1];
    if (inStr) {
      stripped += ch;
      if (esc) {
        esc = false;
      } else if (ch === "\\") {
        esc = true;
      } else if (ch === '"') {
        inStr = false;
      }
      i++;
      continue;
    }
    if (ch === '"') {
      inStr = true;
      stripped += ch;
      i++;
      continue;
    }
    if (ch === "/" && next === "/") {
      i += 2;
      while (i < src.length && src[i] !== "\n" && src[i] !== "\r") i++;
      continue;
    }
    if (ch === "/" && next === "*") {
      i += 2;
      while (i < src.length && !(src[i] === "*" && src[i + 1] === "/")) i++;
      i += 2;
      continue;
    }
    stripped += ch;
    i++;
  }
  let out = "";
  inStr = false;
  esc = false;
  for (let j = 0; j < stripped.length; j++) {
    const ch = stripped[j];
    if (inStr) {
      out += ch;
      if (esc) esc = false;
      else if (ch === "\\") esc = true;
      else if (ch === '"') inStr = false;
      continue;
    }
    if (ch === '"') {
      inStr = true;
      out += ch;
      continue;
    }
    if (ch === ",") {
      let k = j + 1;
      while (k < stripped.length && /\s/.test(stripped[k])) k++;
      if (stripped[k] === "}" || stripped[k] === "]") {
        continue;
      }
    }
    out += ch;
  }
  const trimmed = out.trim();
  return trimmed ? JSON.parse(trimmed) : {};
}
'@

if ($Restore) {
    if (Test-Path $cliJsonPath) {
        if (-not (Test-Path $statePath)) {
            Write-Host "[SKIP] No restore-state.json found; leaving $cliJsonPath keybinds untouched." -ForegroundColor Yellow
        } else {
            $removeJs = $jsoncHelper + @'

const fs = require("fs");
const p = process.argv[2];
const entry = process.argv[3];
const statePath = process.argv[4];
const data = parseJsonc(fs.readFileSync(p, "utf8"));
let state = null;
try {
  state = JSON.parse(fs.readFileSync(statePath, "utf8").replace(/^\uFEFF/, ""));
} catch (_) {}

if (!state) {
  console.log("SKIP: invalid restore-state.json; cli.json left untouched.");
  process.exit(0);
}

if (Array.isArray(data.plugins)) {
  if (!state.pluginExisted) {
    data.plugins = data.plugins.filter((x) => x !== entry);
  }
  if (!state.pluginsExisted && data.plugins.length === 0) {
    delete data.plugins;
  }
}

const written = state.written || {};
if (data.keybinds && typeof data.keybinds === "object") {
  if (state.modelList) {
    const curModel = data.keybinds["model.list"];
    const matchesWritten = written.modelList ? (curModel === written.modelList) : true;
    if (matchesWritten) {
      if (state.modelList.existed) {
        data.keybinds["model.list"] = state.modelList.value;
      } else {
        delete data.keybinds["model.list"];
      }
    }
  }

  if (state.variantCycle && state.variantCycle.addedByInstaller) {
    const curCycle = data.keybinds["variant.cycle"];
    const matchesWrittenCycle = written.variantCycle ? (curCycle === written.variantCycle) : true;
    if (matchesWrittenCycle) {
      delete data.keybinds["variant.cycle"];
    }
  }

  if (!state.keybindsExisted && Object.keys(data.keybinds).length === 0) {
    delete data.keybinds;
  }
}

fs.writeFileSync(p, JSON.stringify(data, null, 2) + "\n", "utf8");
'@
            $tmp = Join-Path $env:TEMP ("oc_tui_restore_" + [guid]::NewGuid().ToString("N") + ".js")
            try {
                [System.IO.File]::WriteAllText($tmp, $removeJs, (New-Object System.Text.UTF8Encoding($false)))
                & $nodeCmd.Source $tmp $cliJsonPath $pluginEntry $statePath
                if ($LASTEXITCODE -ne 0) { throw "Failed to update cli.json" }
                Write-Host "[OK] Restored cli.json keybinds and removed $pluginEntry in $cliJsonPath" -ForegroundColor Green
            } finally {
                Remove-Item $tmp -Force -ErrorAction SilentlyContinue
            }
        }
    }
    if (Test-Path $pluginDir) {
        Remove-Item -Path $pluginDir -Recurse -Force
        Write-Host "[OK] Removed plugin directory: $pluginDir" -ForegroundColor Green
    }
    return
}

New-Item -ItemType Directory -Path $ConfigDir -Force | Out-Null
New-Item -ItemType Directory -Path $pluginDir -Force | Out-Null

$pkgJson = @'
{
  "name": "local-variant-hotkeys",
  "private": true,
  "type": "module",
  "exports": {
    "./tui": "./tui.ts"
  }
}
'@
[System.IO.File]::WriteAllText((Join-Path $pluginDir "package.json"), $pkgJson.Trim() + "`n", (New-Object System.Text.UTF8Encoding($false)))

$tuiTs = @"
import { Plugin } from "@opencode/plugin/tui"

const shortcuts = [
  { bind: "$($Tier1Key.ToLower().Trim())", variant: "low" },
  { bind: "$($Tier2Key.ToLower().Trim())", variant: "medium" },
  { bind: "$($Tier3Key.ToLower().Trim())", variant: "high" },
  { bind: "$($Tier4Key.ToLower().Trim())", variant: "xhigh" },
]

export default Plugin.define({
  id: "local.variant-hotkeys",
  setup(context) {
    context.keymap.layer(() => ({
      mode: "global",
      commands: shortcuts.map(({ bind, variant }) => ({
        id: ``local.variant-hotkeys.${'$'}{variant}``,
        title: ``Set reasoning effort: ${'$'}{variant}``,
        bind,
        run() {
          if (context.ui.model.variant.set(variant)) return
          context.ui.toast.show({
            message: ``The current model does not offer the "${'$'}{variant}" variant.``,
            variant: "warning",
          })
        },
      })),
    }))
  },
})
"@
[System.IO.File]::WriteAllText((Join-Path $pluginDir "tui.ts"), $tuiTs.Trim() + "`n", (New-Object System.Text.UTF8Encoding($false)))
Write-Host "[1/2] Installed TUI plugin into $pluginDir" -ForegroundColor Green

if ((Test-Path $cliJsonPath) -and (-not (Test-Path $backupPath))) {
    Copy-Item -Path $cliJsonPath -Destination $backupPath -Force
    Write-Host "      Backed up existing cli.json -> $backupPath" -ForegroundColor DarkGray
}

$mergeJs = $jsoncHelper + @'

const fs = require("fs");
const p = process.argv[2];
const entry = process.argv[3];
const modelKey = process.argv[4];
const statePath = process.argv[5];
const cliJsonExisted = fs.existsSync(p);
let data = {};
if (cliJsonExisted) {
  data = parseJsonc(fs.readFileSync(p, "utf8"));
}

const hadKeybinds = Boolean(data.keybinds && typeof data.keybinds === "object");
const hadPlugins = Array.isArray(data.plugins);
const hadPluginEntry = hadPlugins && data.plugins.includes(entry);
const hadModelList = hadKeybinds && Object.prototype.hasOwnProperty.call(data.keybinds, "model.list");
const origModelList = hadModelList ? data.keybinds["model.list"] : null;
const hadVariantCycle = hadKeybinds && Object.prototype.hasOwnProperty.call(data.keybinds, "variant.cycle");
const origVariantCycle = hadVariantCycle ? data.keybinds["variant.cycle"] : null;

// Persist pre-install state once, and always update last-written values
let state;
if (statePath && fs.existsSync(statePath)) {
  state = JSON.parse(fs.readFileSync(statePath, "utf8").replace(/^\uFEFF/, ""));
} else {
  state = {
    cliJsonExisted,
    keybindsExisted: hadKeybinds,
    pluginsExisted: hadPlugins,
    pluginExisted: hadPluginEntry,
    modelList: { existed: hadModelList, value: origModelList },
    variantCycle: { existed: hadVariantCycle, value: origVariantCycle, addedByInstaller: !hadVariantCycle }
  };
}

if (!data.keybinds || typeof data.keybinds !== "object") {
  data.keybinds = {};
}
data.keybinds["model.list"] = modelKey;
let wroteVariantCycle = null;
if (!data.keybinds["variant.cycle"]) {
  data.keybinds["variant.cycle"] = "ctrl+t";
  wroteVariantCycle = "ctrl+t";
} else if (state.variantCycle && state.variantCycle.addedByInstaller) {
  wroteVariantCycle = data.keybinds["variant.cycle"];
}
state.written = {
  modelList: modelKey,
  variantCycle: wroteVariantCycle
};
if (statePath) {
  fs.writeFileSync(statePath, JSON.stringify(state, null, 2) + "\n", "utf8");
}
if (!Array.isArray(data.plugins)) {
  data.plugins = [];
}
if (!data.plugins.includes(entry)) {
  data.plugins.push(entry);
}
fs.writeFileSync(p, JSON.stringify(data, null, 2) + "\n", "utf8");
'@

$tmpMerge = Join-Path $env:TEMP ("oc_tui_merge_" + [guid]::NewGuid().ToString("N") + ".js")
try {
    [System.IO.File]::WriteAllText($tmpMerge, $mergeJs, (New-Object System.Text.UTF8Encoding($false)))
    & $nodeCmd.Source $tmpMerge $cliJsonPath $pluginEntry ($ModelKey.ToLower().Trim()) $statePath
    if ($LASTEXITCODE -ne 0) { throw "Failed to merge cli.json" }
} finally {
    Remove-Item $tmpMerge -Force -ErrorAction SilentlyContinue
}

Write-Host "[2/2] Merged keybinds and plugin into $cliJsonPath" -ForegroundColor Green
Write-Host ""
Write-Host "Hotkeys configured (restart OpenCode TUI to apply):" -ForegroundColor Cyan
Write-Host "  $ModelKey -> Open Model List (model.list)"
Write-Host "  $Tier1Key / $Tier2Key / $Tier3Key / $Tier4Key -> Reasoning Effort (low / medium / high / xhigh)"
