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
    Write-Error "Node.js ('node') was not found in PATH. Please install Node.js first."
    exit 1
}

$pluginDir = Join-Path $ConfigDir "variant-hotkeys"
$cliJsonPath = Join-Path $ConfigDir "cli.json"
$backupPath = "$cliJsonPath.bak-before-tui-hotkeys"
$pluginEntry = "./variant-hotkeys"

if ($Restore) {
    if (Test-Path $pluginDir) {
        Remove-Item -Path $pluginDir -Recurse -Force
        Write-Host "[OK] Removed plugin directory: $pluginDir" -ForegroundColor Green
    }
    if (Test-Path $cliJsonPath) {
        $removeJs = @'
const fs = require("fs");
const p = process.argv[2];
const entry = process.argv[3];
const data = JSON.parse(fs.readFileSync(p, "utf8").replace(/^\uFEFF/, ""));
if (Array.isArray(data.plugins)) {
  data.plugins = data.plugins.filter((x) => x !== entry);
}
if (data.keybinds && data.keybinds["model.list"]) {
  delete data.keybinds["model.list"];
}
fs.writeFileSync(p, JSON.stringify(data, null, 2) + "\n", "utf8");
'@
        $tmp = Join-Path $env:TEMP ("oc_tui_restore_" + [guid]::NewGuid().ToString("N") + ".js")
        try {
            [System.IO.File]::WriteAllText($tmp, $removeJs, (New-Object System.Text.UTF8Encoding($false)))
            & $nodeCmd.Source $tmp $cliJsonPath $pluginEntry
            if ($LASTEXITCODE -ne 0) { throw "Failed to update cli.json" }
            Write-Host "[OK] Cleaned $pluginEntry and model.list binding from $cliJsonPath" -ForegroundColor Green
        } finally {
            Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        }
    }
    exit 0
}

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

$mergeJs = @'
const fs = require("fs");
const p = process.argv[2];
const entry = process.argv[3];
const modelKey = process.argv[4];
let data = {};
if (fs.existsSync(p)) {
  data = JSON.parse(fs.readFileSync(p, "utf8").replace(/^\uFEFF/, ""));
}
if (!data.keybinds || typeof data.keybinds !== "object") {
  data.keybinds = {};
}
data.keybinds["model.list"] = modelKey;
if (!data.keybinds["variant.cycle"]) {
  data.keybinds["variant.cycle"] = "ctrl+t";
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
    & $nodeCmd.Source $tmpMerge $cliJsonPath $pluginEntry ($ModelKey.ToLower().Trim())
    if ($LASTEXITCODE -ne 0) { throw "Failed to merge cli.json" }
} finally {
    Remove-Item $tmpMerge -Force -ErrorAction SilentlyContinue
}

Write-Host "[2/2] Merged keybinds and plugin into $cliJsonPath" -ForegroundColor Green
Write-Host ""
Write-Host "Hotkeys configured (restart OpenCode TUI to apply):" -ForegroundColor Cyan
Write-Host "  $ModelKey -> Open Model List (model.list)"
Write-Host "  $Tier1Key / $Tier2Key / $Tier3Key / $Tier4Key -> Reasoning Effort (low / medium / high / xhigh)"
