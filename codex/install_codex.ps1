<#
.SYNOPSIS
  [EXPERIMENTAL / NOT TESTED LOCALLY]
  Install Codex CLI reasoning-effort profile overlays and the cross-tool Agent Skill.

.DESCRIPTION
  Installs non-destructive assets with manifest tracking so existing user files are
  never overwritten or deleted:
    1. Per-profile TOML overlays into $env:USERPROFILE\.codex\
       (effort-low.config.toml .. effort-xhigh.config.toml)
    2. The cross-tool Agent Skill into $env:USERPROFILE\.agents\skills\thinking-hotkeys\SKILL.md
  Only files created by this installer (and unmodified by the user) are removed on -Restore.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\codex\install_codex.ps1
  powershell -ExecutionPolicy Bypass -File .\codex\install_codex.ps1 -Restore
#>
param(
    [string]$CodexHome = (Join-Path $env:USERPROFILE ".codex"),
    [string]$AgentsSkillsDir = (Join-Path $env:USERPROFILE ".agents\skills\thinking-hotkeys"),
    [switch]$Restore
)

$ErrorActionPreference = "Stop"

Write-Host "=== Codex Support Installer [EXPERIMENTAL / NOT TESTED LOCALLY] ===" -ForegroundColor Yellow

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $scriptRoot
$profilesSrc = Join-Path $scriptRoot "profiles"
$skillSrc = Join-Path $repoRoot "skills\thinking-hotkeys\SKILL.md"
$manifestName = ".thinking-hotkeys-manifest.json"
$profileFiles = @(
    "effort-low.config.toml",
    "effort-medium.config.toml",
    "effort-high.config.toml",
    "effort-xhigh.config.toml"
)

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

function Install-ManagedFile([string]$SrcPath, [string]$DestDir, [string]$FileName, [hashtable]$Manifest) {
    $dst = Join-Path $DestDir $FileName
    if (Test-Path $dst) {
        if (-not $Manifest.ContainsKey($FileName)) {
            Write-Host "[SKIP] Preserved existing user file: $dst" -ForegroundColor Yellow
            return $false
        }
        $curHash = Get-FileSha256 $dst
        if ($curHash -ne $Manifest[$FileName]) {
            Write-Host "[SKIP] Preserved user-modified file: $dst" -ForegroundColor Yellow
            return $false
        }
    }
    Copy-Item -Path $SrcPath -Destination $dst -Force
    $Manifest[$FileName] = Get-FileSha256 $dst
    return $true
}

function Restore-ManagedDir([string]$Dir, [bool]$RemoveDirIfEmpty) {
    if (-not (Test-Path $Dir)) { return }
    $mp = Join-Path $Dir $manifestName
    if (-not (Test-Path $mp)) {
        Write-Host "[SKIP] No installer manifest in $Dir; leaving existing files untouched." -ForegroundColor Yellow
        return
    }
    $manifest = Read-Manifest $Dir
    foreach ($fileName in @($manifest.Keys)) {
        $dst = Join-Path $Dir $fileName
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
    if ($RemoveDirIfEmpty) {
        $remaining = @(Get-ChildItem -Path $Dir -Force -ErrorAction SilentlyContinue)
        if ($remaining.Count -eq 0) {
            Remove-Item -Path $Dir -Force
            Write-Host "[OK] Removed empty directory: $Dir" -ForegroundColor Green
        } else {
            Write-Host "[INFO] Kept non-empty directory: $Dir" -ForegroundColor DarkGray
        }
    }
}

if ($Restore) {
    Restore-ManagedDir $CodexHome $false
    Restore-ManagedDir $AgentsSkillsDir $true
    return
}

# Detect installed Codex surfaces (informational)
$codexCli = Get-Command codex -ErrorAction SilentlyContinue
if ($codexCli) {
    Write-Host "[Detected] Codex CLI: $($codexCli.Source)" -ForegroundColor Green
} else {
    Write-Host "[Info] 'codex' CLI not detected in PATH (files will still be staged cleanly)." -ForegroundColor DarkYellow
}

# 1. Install profile overlays into ~/.codex/ without overwriting user files
New-Item -ItemType Directory -Path $CodexHome -Force | Out-Null
$codexManifest = Read-Manifest $CodexHome
$installedProfiles = 0
foreach ($f in $profileFiles) {
    $src = Join-Path $profilesSrc $f
    if (Test-Path $src) {
        if (Install-ManagedFile $src $CodexHome $f $codexManifest) {
            $installedProfiles++
        }
    }
}
Write-Manifest $CodexHome $codexManifest
Write-Host "[1/2] Installed $installedProfiles reasoning effort profile overlay(s) into $CodexHome" -ForegroundColor Green
Write-Host "      (Existing config.toml and any pre-existing user files were left untouched.)" -ForegroundColor DarkGray

# 2. Install SKILL.md into ~/.agents/skills/thinking-hotkeys/ without overwriting user files
if (Test-Path $skillSrc) {
    New-Item -ItemType Directory -Path $AgentsSkillsDir -Force | Out-Null
    $skillManifest = Read-Manifest $AgentsSkillsDir
    if (Install-ManagedFile $skillSrc $AgentsSkillsDir "SKILL.md" $skillManifest) {
        Write-Host "[2/2] Installed Codex-compatible Agent Skill to $AgentsSkillsDir\SKILL.md" -ForegroundColor Green
    }
    Write-Manifest $AgentsSkillsDir $skillManifest
} else {
    Write-Warning "Could not find SKILL.md at $skillSrc"
}

Write-Host ""
Write-Host "Verified Codex CLI usage:" -ForegroundColor Cyan
Write-Host "  In-session model & effort picker : type /model"
Write-Host "  Launch with profile overlay      : codex --profile effort-low | effort-medium | effort-high | effort-xhigh"
Write-Host "  One-off CLI override             : codex -c model_reasoning_effort=`"high`""
Write-Host ""
Write-Host "Optional PowerShell profile aliases (add to `$PROFILE if desired):" -ForegroundColor DarkGray
Write-Host '  function codex-low   { codex --profile effort-low   @args }'
Write-Host '  function codex-med   { codex --profile effort-medium @args }'
Write-Host '  function codex-high  { codex --profile effort-high  @args }'
Write-Host '  function codex-xhigh { codex --profile effort-xhigh @args }'
