<#
.SYNOPSIS
  [EXPERIMENTAL / NOT TESTED LOCALLY]
  Install Codex CLI reasoning-effort profile overlays and the cross-tool Agent Skill.

.DESCRIPTION
  Because OpenAI Codex (CLI / Desktop / VS Code Extension) does not currently ship
  native single-key shortcuts for jumping directly to Low/Medium/High/Xhigh reasoning
  effort, this script installs only verified, non-destructive assets:
    1. Per-profile TOML overlays into $env:USERPROFILE\.codex\
       (effort-low.config.toml, effort-medium.config.toml, effort-high.config.toml, effort-xhigh.config.toml)
       without modifying your existing config.toml.
    2. The cross-tool Agent Skill into $env:USERPROFILE\.agents\skills\thinking-hotkeys\SKILL.md
       so Codex agents can detect your installed Codex surface/version and adapt shortcuts.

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
$profileFiles = @(
    "effort-low.config.toml",
    "effort-medium.config.toml",
    "effort-high.config.toml",
    "effort-xhigh.config.toml"
)

if ($Restore) {
    foreach ($f in $profileFiles) {
        $dst = Join-Path $CodexHome $f
        if (Test-Path $dst) {
            Remove-Item -Path $dst -Force
            Write-Host "[OK] Removed $dst" -ForegroundColor Green
        }
    }
    if (Test-Path $AgentsSkillsDir) {
        Remove-Item -Path $AgentsSkillsDir -Recurse -Force
        Write-Host "[OK] Removed skill directory: $AgentsSkillsDir" -ForegroundColor Green
    }
    exit 0
}

# Detect installed Codex surfaces (informational)
$codexCli = Get-Command codex -ErrorAction SilentlyContinue
if ($codexCli) {
    Write-Host "[Detected] Codex CLI: $($codexCli.Source)" -ForegroundColor Green
} else {
    Write-Host "[Info] 'codex' CLI not detected in PATH (files will still be staged cleanly)." -ForegroundColor DarkYellow
}

# 1. Copy profile overlays into ~/.codex/
New-Item -ItemType Directory -Path $CodexHome -Force | Out-Null
foreach ($f in $profileFiles) {
    $src = Join-Path $profilesSrc $f
    $dst = Join-Path $CodexHome $f
    if (Test-Path $src) {
        Copy-Item -Path $src -Destination $dst -Force
    }
}
Write-Host "[1/2] Installed reasoning effort profile overlays into $CodexHome" -ForegroundColor Green
Write-Host "      (Existing config.toml was left untouched.)" -ForegroundColor DarkGray

# 2. Install SKILL.md into ~/.agents/skills/thinking-hotkeys/
if (Test-Path $skillSrc) {
    New-Item -ItemType Directory -Path $AgentsSkillsDir -Force | Out-Null
    Copy-Item -Path $skillSrc -Destination (Join-Path $AgentsSkillsDir "SKILL.md") -Force
    Write-Host "[2/2] Installed Codex-compatible Agent Skill to $AgentsSkillsDir\SKILL.md" -ForegroundColor Green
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
