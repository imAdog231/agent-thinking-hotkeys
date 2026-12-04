<#
.SYNOPSIS
  Install or restore the OpenCode Desktop GUI hotkeys plugin.

.DESCRIPTION
  Installs the local experimental GUI plugin (@opencode/plugin/gui) into:
    $env:USERPROFILE\.config\opencode\desktop-variant-hotkeys\
  and registers "./desktop-variant-hotkeys" inside:
    $env:USERPROFILE\.config\opencode\opencode.json
  Uses manifest tracking (.thinking-hotkeys-manifest.json) so pre-existing or
  user-modified files are never overwritten or deleted. On -Restore, unregisters
  opencode.json first before removing installer-managed files.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\opencode\desktop\install_opencode_desktop.ps1
  powershell -ExecutionPolicy Bypass -File .\opencode\desktop\install_opencode_desktop.ps1 -Restore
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

Write-Host "=== OpenCode Desktop Hotkeys Plugin Installer ===" -ForegroundColor Cyan

$nodeCmd = Get-Command node -ErrorAction SilentlyContinue
if (-not $nodeCmd) {
    throw "Node.js ('node') was not found in PATH. Please install Node.js first."
}

$pluginDir = Join-Path $ConfigDir "desktop-variant-hotkeys"
$configPath = Join-Path $ConfigDir "opencode.json"
$backupPath = "$configPath.bak-before-desktop-hotkeys"
$manifestName = ".thinking-hotkeys-manifest.json"
$pluginEntry = "./desktop-variant-hotkeys"

function Get-FileSha256([string]$Path) {
    return (Get-FileHash -Path $Path -Algorithm SHA256).Hash.ToLower()
}

function Read-Manifest([string]$Dir) {
    $mp = Join-Path $Dir $manifestName
    $map = @{}
    if (Test-Path $mp) {
        try {
            $raw = [System.IO.File]::ReadAllText($mp, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF)
            $obj = $raw | ConvertFrom-Json
            if ($obj.files) {
                foreach ($prop in $obj.files.PSObject.Properties) {
                    $map[$prop.Name] = [string]$prop.Value
                }
            }
        } catch {}
    }
    return $map
}

function Write-Manifest([string]$Dir, [hashtable]$Map) {
    $mp = Join-Path $Dir $manifestName
    if ($Map.Count -eq 0) {
        if (Test-Path $mp) { Remove-Item -Path $mp -Force }
        return
    }
    $ordered = [ordered]@{}
    foreach ($k in ($Map.Keys | Sort-Object)) { $ordered[$k] = $Map[$k] }
    $json = ([ordered]@{ managedBy = "agent-thinking-hotkeys"; files = $ordered } | ConvertTo-Json -Depth 4) + "`n"
    [System.IO.File]::WriteAllText($mp, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Test-IsLegacyInstallerFile([string]$Path, [string]$FileName) {
    try {
        $txt = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF)
        if ($FileName -eq "package.json") {
            return ($txt -match '"name"\s*:\s*"local-desktop-variant-hotkeys"' -and $txt -match '"\./gui-experimental"\s*:\s*"\./gui-experimental\.cjs"')
        }
        if ($FileName -eq "gui-experimental.cjs") {
            return ($txt -match 'require\("@opencode/plugin/gui"\)' -and $txt -match 'id:\s*"model-picker"' -and $txt -match 'ctx\.commands\.run\("model\.choose"\)' -and $txt -match 'activeComposer\?\.setVariant')
        }
    } catch {}
    return $false
}

function Write-ManagedTextFile([string]$DestDir, [string]$FileName, [string]$Content, [hashtable]$Manifest, [bool]$HadManifest) {
    $dst = Join-Path $DestDir $FileName
    if (Test-Path $dst) {
        if (-not $Manifest.ContainsKey($FileName)) {
            if ((-not $HadManifest) -and (Test-IsLegacyInstallerFile $dst $FileName)) {
                Write-Host "[INFO] Adopting legacy v1.0.x installer file into manifest: $dst" -ForegroundColor DarkGray
            } else {
                Write-Host "[SKIP] Preserved existing user file: $dst" -ForegroundColor Yellow
                return $false
            }
        } else {
            $curHash = Get-FileSha256 $dst
            if ($curHash -ne $Manifest[$FileName]) {
                Write-Host "[SKIP] Preserved user-modified file: $dst" -ForegroundColor Yellow
                return $false
            }
        }
    }
    [System.IO.File]::WriteAllText($dst, $Content, (New-Object System.Text.UTF8Encoding($false)))
    $Manifest[$FileName] = Get-FileSha256 $dst
    return $true
}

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
  // Remove trailing commas before ] or } outside strings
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
    # Step 1: Unregister from opencode.json FIRST so a config parse/write failure never leaves a dangling reference
    if (Test-Path $configPath) {
        $removeJs = $jsoncHelper + @'

const fs = require("fs");
const p = process.argv[2];
const entry = process.argv[3];
const data = parseJsonc(fs.readFileSync(p, "utf8"));
if (Array.isArray(data.plugins)) {
  data.plugins = data.plugins.filter((x) => x !== entry);
}
fs.writeFileSync(p, JSON.stringify(data, null, 2) + "\n", "utf8");
'@
        $tmp = Join-Path $env:TEMP ("oc_desk_restore_" + [guid]::NewGuid().ToString("N") + ".js")
        try {
            [System.IO.File]::WriteAllText($tmp, $removeJs, (New-Object System.Text.UTF8Encoding($false)))
            & $nodeCmd.Source $tmp $configPath $pluginEntry
            if ($LASTEXITCODE -ne 0) { throw "Failed to update opencode.json; plugin files were left untouched." }
            Write-Host "[OK] Unregistered $pluginEntry from $configPath" -ForegroundColor Green
        } finally {
            Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        }
    }

    # Step 2: Remove ONLY installer-managed unmodified files; remove directory only if completely empty
    if (Test-Path $pluginDir) {
        $mp = Join-Path $pluginDir $manifestName
        if (-not (Test-Path $mp)) {
            Write-Host "[SKIP] No installer manifest in $pluginDir; leaving existing files untouched." -ForegroundColor Yellow
        } else {
            $manifest = Read-Manifest $pluginDir
            foreach ($fileName in @($manifest.Keys)) {
                $dst = Join-Path $pluginDir $fileName
                if (Test-Path $dst) {
                    $curHash = Get-FileSha256 $dst
                    if ($curHash -eq $manifest[$fileName]) {
                        Remove-Item -Path $dst -Force
                        Write-Host "[OK] Removed managed file: $dst" -ForegroundColor Green
                    } else {
                        Write-Host "[SKIP] Preserved user-modified file: $dst" -ForegroundColor Yellow
                    }
                }
            }
            Remove-Item -Path $mp -Force -ErrorAction SilentlyContinue
            if (@(Get-ChildItem -Path $pluginDir -Force -ErrorAction SilentlyContinue).Count -eq 0) {
                Remove-Item -Path $pluginDir -Force
                Write-Host "[OK] Removed empty plugin directory: $pluginDir" -ForegroundColor Green
            } else {
                Write-Host "[INFO] Kept non-empty plugin directory: $pluginDir" -ForegroundColor DarkGray
            }
        }
    }

    Write-Host "Restart OpenCode Desktop for changes to take effect." -ForegroundColor Yellow
    return
}

# Create directories
New-Item -ItemType Directory -Path $ConfigDir -Force | Out-Null
New-Item -ItemType Directory -Path $pluginDir -Force | Out-Null

$hadManifest = Test-Path (Join-Path $pluginDir $manifestName)
$manifest = Read-Manifest $pluginDir

$pkgJson = @'
{
  "name": "local-desktop-variant-hotkeys",
  "private": true,
  "exports": {
    "./gui-experimental": "./gui-experimental.cjs"
  }
}
'@
[void](Write-ManagedTextFile $pluginDir "package.json" ($pkgJson.Trim() + "`n") $manifest $hadManifest)

$guiJs = @"
const { Command, Plugin } = require("@opencode/plugin/gui")

const MODEL_KEY = "$($ModelKey.ToLower().Trim())"
const shortcuts = [
  { bind: "$($Tier1Key.ToLower().Trim())", variant: "low", label: "Low" },
  { bind: "$($Tier2Key.ToLower().Trim())", variant: "medium", label: "Medium" },
  { bind: "$($Tier3Key.ToLower().Trim())", variant: "high", label: "High" },
  { bind: "$($Tier4Key.ToLower().Trim())", variant: "xhigh", label: "Xhigh" },
]

exports.default = Plugin.define({
  os: ["windows"],
  setup(ctx) {
    ctx.add(Command, () => ({
      id: "model-picker",
      title: ctx.t("command.model.choose"),
      section: "model",
      bind: MODEL_KEY,
      editable: true,
      run() {
        if (!ctx.commands.run("model.choose")) return false
      },
    }))

    for (const { bind, variant, label } of shortcuts) {
      ctx.add(Command, () => {
        const composer = ctx.screen.current()?.composer

        return {
          id: ``reasoning.${'$'}{variant}``,
          title: ``Set reasoning effort: ${'$'}{label}``,
          section: "model",
          bind,
          editable: true,
          enabled: typeof composer?.setVariant === "function" && !!composer.model(),
          run() {
            const activeComposer = ctx.screen.current()?.composer
            if (!activeComposer?.setVariant) return false
            if (activeComposer.setVariant(variant)) return
            ctx.toast.show({
              variant: "error",
              title: ``The current model does not offer ${'$'}{label} reasoning effort.``,
            })
          },
        }
      })
    }
  },
})
"@
[void](Write-ManagedTextFile $pluginDir "gui-experimental.cjs" ($guiJs.Trim() + "`n") $manifest $hadManifest)
Write-Manifest $pluginDir $manifest
Write-Host "[1/2] Installed GUI plugin into $pluginDir" -ForegroundColor Green

# Backup and merge opencode.json
if (Test-Path $configPath) {
    if (-not (Test-Path $backupPath)) {
        Copy-Item -Path $configPath -Destination $backupPath -Force
        Write-Host "      Backed up existing opencode.json -> $backupPath" -ForegroundColor DarkGray
    }
}

$mergeJs = $jsoncHelper + @'

const fs = require("fs");
const p = process.argv[2];
const entry = process.argv[3];
let data = {};
if (fs.existsSync(p)) {
  data = parseJsonc(fs.readFileSync(p, "utf8"));
}
if (!Array.isArray(data.plugins)) {
  data.plugins = [];
}
if (!data.plugins.includes(entry)) {
  data.plugins.push(entry);
}
fs.writeFileSync(p, JSON.stringify(data, null, 2) + "\n", "utf8");
'@

$tmpMerge = Join-Path $env:TEMP ("oc_desk_merge_" + [guid]::NewGuid().ToString("N") + ".js")
try {
    [System.IO.File]::WriteAllText($tmpMerge, $mergeJs, (New-Object System.Text.UTF8Encoding($false)))
    & $nodeCmd.Source $tmpMerge $configPath $pluginEntry
    if ($LASTEXITCODE -ne 0) { throw "Failed to merge opencode.json" }
} finally {
    Remove-Item $tmpMerge -Force -ErrorAction SilentlyContinue
}

Write-Host "[2/2] Registered '$pluginEntry' in $configPath" -ForegroundColor Green
Write-Host ""
Write-Host "Hotkeys configured (restart OpenCode Desktop to apply):" -ForegroundColor Cyan
Write-Host "  $ModelKey -> Choose Model"
Write-Host "  $Tier1Key / $Tier2Key / $Tier3Key / $Tier4Key -> Reasoning Effort (Low / Medium / High / Xhigh)"
