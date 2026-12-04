# Agent Thinking Hotkeys - unified installer (ASCII only, UTF-8 without BOM)
# [SYNOPSIS]
#   Unified installer for Agent Thinking Hotkeys (Antigravity 2.0, OpenCode Desktop, OpenCode TUI, Codex).
#
# [DESCRIPTION]
#   Installs or restores unified keyboard shortcuts across AI coding agents:
#     - Model Switcher   : Alt+Q (default, customizable via -ModelKey)
#     - Thinking Depth   : Alt+1 / Alt+2 / Alt+3 / Alt+4 (Low / Medium / High / Extra High; customizable via -Tier1Key..-Tier4Key)
#
# [LINK]
#   https://github.com/imAdog231/agent-thinking-hotkeys
#
# [EXAMPLE]
#   # One-line remote install (interactive menu; downloads repo snapshot to %TEMP% automatically)
#   irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1 | iex
#
#   # One-line remote install or restore with parameters
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target All -Restore
#
#   # Interactive menu (local clone)
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
#
#   # Install for specific target(s)
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Antigravity
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target OpenCodeDesktop
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target OpenCodeTUI
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target Codex
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target All
#
#   # Custom hotkeys
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target All -ModelKey "alt+m" -Tier1Key "alt+1" -Tier2Key "alt+2" -Tier3Key "alt+3" -Tier4Key "alt+4"
#
#   # Restore / uninstall
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target All -Restore
param(
    [ValidateSet("Antigravity", "OpenCodeDesktop", "OpenCodeTUI", "Codex", "All", "")]
    [string]$Target = "",
    [string]$ModelKey = "alt+q",
    [string]$Tier1Key = "alt+1",
    [string]$Tier2Key = "alt+2",
    [string]$Tier3Key = "alt+3",
    [string]$Tier4Key = "alt+4",
    [switch]$Restore,
    [switch]$NoLaunch,
    [switch]$ForceClose,
    [switch]$InstallSkillOnly,
    [string]$Ref = "main",
    [string]$ZipUrl = ""
)

$ErrorActionPreference = "Stop"
$RepoUrl = "https://github.com/imAdog231/agent-thinking-hotkeys"
if ([string]::IsNullOrWhiteSpace($ZipUrl)) {
    if ($Ref -match '^v\d') {
        $ZipUrl = "$RepoUrl/archive/refs/tags/$Ref.zip"
    } else {
        $ZipUrl = "$RepoUrl/archive/refs/heads/$Ref.zip"
    }
}
$scriptPath = $MyInvocation.MyCommand.Path
$repoRoot = if ($scriptPath) { Split-Path -Parent $scriptPath } else { "" }
$tempBootstrapDir = $null

# Support running directly via: irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1 | iex
if ([string]::IsNullOrWhiteSpace($repoRoot) -or -not (Test-Path (Join-Path $repoRoot "antigravity\patch_antigravity.ps1"))) {
    $tempBootstrapDir = Join-Path $env:TEMP ("agent-thinking-hotkeys-" + [guid]::NewGuid().ToString("N"))
    $zipFile = Join-Path $tempBootstrapDir "repo.zip"
    New-Item -ItemType Directory -Path $tempBootstrapDir -Force | Out-Null
    Write-Host "Downloading repository bundle from $ZipUrl ..." -ForegroundColor Cyan
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.ServicePointManager]::SecurityProtocol
    } catch {}
    Invoke-WebRequest -Uri $ZipUrl -OutFile $zipFile -UseBasicParsing
    Expand-Archive -Path $zipFile -DestinationPath $tempBootstrapDir -Force
    $extracted = Get-ChildItem -Path $tempBootstrapDir -Directory | Where-Object {
        Test-Path (Join-Path $_.FullName "antigravity\patch_antigravity.ps1")
    } | Select-Object -First 1
    if (-not $extracted) {
        if (Test-Path $tempBootstrapDir) {
            Remove-Item -Path $tempBootstrapDir -Recurse -Force -ErrorAction SilentlyContinue
        }
        throw "Failed to locate repository root inside extracted archive from $ZipUrl"
    }
    $repoRoot = $extracted.FullName
}

function Show-Banner {
    Write-Host ""
    Write-Host "=====================================================" -ForegroundColor Cyan
    Write-Host "   Agent Thinking Hotkeys - Unified Installer" -ForegroundColor Cyan
    Write-Host "=====================================================" -ForegroundColor Cyan
    Write-Host "  Model Picker  : $ModelKey" -ForegroundColor Gray
    Write-Host "  Thinking 1..4 : $Tier1Key / $Tier2Key / $Tier3Key / $Tier4Key" -ForegroundColor Gray
    if ($Restore) {
        Write-Host "  Mode          : RESTORE / UNINSTALL" -ForegroundColor Yellow
    } else {
        Write-Host "  Mode          : INSTALL / APPLY" -ForegroundColor Green
    }
    Write-Host ""
}

function Install-CrossToolSkills {
    $skillSrc = Join-Path $repoRoot "skills\thinking-hotkeys\SKILL.md"
    if (-not (Test-Path $skillSrc)) {
        Write-Warning "Skill file not found at $skillSrc"
        return
    }
    $manifestName = ".thinking-hotkeys-manifest.json"
    $targets = @(
        (Join-Path $env:USERPROFILE ".agents\skills\thinking-hotkeys")
    )
    if (Test-Path (Join-Path $env:USERPROFILE ".gemini\config")) {
        $targets += (Join-Path $env:USERPROFILE ".gemini\config\skills\thinking-hotkeys")
    }
    if (Test-Path (Join-Path $env:USERPROFILE ".config\opencode")) {
        $targets += (Join-Path $env:USERPROFILE ".config\opencode\skills\thinking-hotkeys")
    }
    foreach ($dir in $targets) {
        $mp = Join-Path $dir $manifestName
        $dst = Join-Path $dir "SKILL.md"
        if ($Restore) {
            if (-not (Test-Path $dir)) { continue }
            if (-not (Test-Path $mp)) {
                Write-Host "[SKIP] No installer manifest in $dir; leaving existing files untouched." -ForegroundColor Yellow
                continue
            }
            $managedHash = $null
            try {
                $mObj = ([System.IO.File]::ReadAllText($mp, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF)) | ConvertFrom-Json
                if ($mObj.files -and $mObj.files."SKILL.md") { $managedHash = [string]$mObj.files."SKILL.md" }
            } catch {}
            if ($managedHash -and (Test-Path $dst)) {
                $curHash = (Get-FileHash -Path $dst -Algorithm SHA256).Hash.ToLower()
                if ($curHash -eq $managedHash) {
                    Remove-Item -Path $dst -Force
                    Write-Host "[OK] Removed managed skill: $dst" -ForegroundColor Green
                } else {
                    Write-Host "[SKIP] Preserved user-modified skill: $dst" -ForegroundColor Yellow
                }
            }
            Remove-Item -Path $mp -Force -ErrorAction SilentlyContinue
            if (@(Get-ChildItem -Path $dir -Force -ErrorAction SilentlyContinue).Count -eq 0) {
                Remove-Item -Path $dir -Force
                Write-Host "[OK] Removed empty skill directory: $dir" -ForegroundColor Green
            }
        } else {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
            $managedHash = $null
            if (Test-Path $mp) {
                try {
                    $mObj = ([System.IO.File]::ReadAllText($mp, [System.Text.Encoding]::UTF8).TrimStart([char]0xFEFF)) | ConvertFrom-Json
                    if ($mObj.files -and $mObj.files."SKILL.md") { $managedHash = [string]$mObj.files."SKILL.md" }
                } catch {}
            }
            if (Test-Path $dst) {
                if (-not $managedHash) {
                    Write-Host "[SKIP] Preserved existing user skill file: $dst" -ForegroundColor Yellow
                    continue
                }
                $curHash = (Get-FileHash -Path $dst -Algorithm SHA256).Hash.ToLower()
                if ($curHash -ne $managedHash) {
                    Write-Host "[SKIP] Preserved user-modified skill file: $dst" -ForegroundColor Yellow
                    continue
                }
            }
            Copy-Item -Path $skillSrc -Destination $dst -Force
            $newHash = (Get-FileHash -Path $dst -Algorithm SHA256).Hash.ToLower()
            $mJson = ([ordered]@{ managedBy = "agent-thinking-hotkeys"; files = [ordered]@{ "SKILL.md" = $newHash } } | ConvertTo-Json -Depth 4) + "`n"
            [System.IO.File]::WriteAllText($mp, $mJson, (New-Object System.Text.UTF8Encoding($false)))
            Write-Host "[OK] Installed Agent Skill: $dst" -ForegroundColor Green
        }
    }
}

function Invoke-Target([string]$name) {
    switch ($name) {
        "Antigravity" {
            $script = Join-Path $repoRoot "antigravity\patch_antigravity.ps1"
            $params = @{
                ModelKey = $ModelKey
                Tier1Key = $Tier1Key
                Tier2Key = $Tier2Key
                Tier3Key = $Tier3Key
                Tier4Key = $Tier4Key
            }
            if ($Restore) { $params.Restore = $true }
            if ($NoLaunch) { $params.NoLaunch = $true }
            if ($ForceClose) { $params.ForceClose = $true }
            & $script @params
        }
        "OpenCodeDesktop" {
            $script = Join-Path $repoRoot "opencode\desktop\install_opencode_desktop.ps1"
            $params = @{
                ModelKey = $ModelKey
                Tier1Key = $Tier1Key
                Tier2Key = $Tier2Key
                Tier3Key = $Tier3Key
                Tier4Key = $Tier4Key
            }
            if ($Restore) { $params.Restore = $true }
            & $script @params
        }
        "OpenCodeTUI" {
            $script = Join-Path $repoRoot "opencode\tui\install_opencode_tui.ps1"
            $params = @{
                ModelKey = $ModelKey
                Tier1Key = $Tier1Key
                Tier2Key = $Tier2Key
                Tier3Key = $Tier3Key
                Tier4Key = $Tier4Key
            }
            if ($Restore) { $params.Restore = $true }
            & $script @params
        }
        "Codex" {
            $script = Join-Path $repoRoot "codex\install_codex.ps1"
            $params = @{}
            if ($Restore) { $params.Restore = $true }
            & $script @params
        }
    }
}

try {
    Show-Banner

    if ($InstallSkillOnly) {
        Install-CrossToolSkills
        return
    }

    if ([string]::IsNullOrWhiteSpace($Target)) {
        Write-Host "Select target to $(if ($Restore) { 'restore' } else { 'install' }):" -ForegroundColor White
        Write-Host "  [1] Antigravity 2.0 Desktop       (Verified - Electron app.asar patch)"
        Write-Host "  [2] OpenCode Desktop              (Verified - Native GUI plugin)"
        Write-Host "  [3] OpenCode TUI (CLI)            (Verified - Native TUI plugin + cli.json)"
        Write-Host "  [4] Codex CLI / Agent Skill       (Experimental - Profiles + SKILL.md)"
        Write-Host "  [5] All of the above + Skills"
        Write-Host "  [6] Install Agent Skill (SKILL.md) only"
        Write-Host "  [Q] Quit"
        Write-Host ""
        $choice = Read-Host "Enter choice (1-6 / Q)"
        switch ($choice.Trim().ToUpper()) {
            "1" { $Target = "Antigravity" }
            "2" { $Target = "OpenCodeDesktop" }
            "3" { $Target = "OpenCodeTUI" }
            "4" { $Target = "Codex" }
            "5" { $Target = "All" }
            "6" { Install-CrossToolSkills; return }
            "Q" { Write-Host "Bye."; return }
            default { Write-Error "Invalid selection: $choice"; return }
        }
    }

    $summaryRows = @()
    if ($Target -eq "All") {
        $allTargets = @("Antigravity", "OpenCodeDesktop", "OpenCodeTUI", "Codex")
        foreach ($t in $allTargets) {
            Write-Host ""
            Write-Host ">>> Running target: $t" -ForegroundColor Magenta
            if ($t -eq "Antigravity") {
                $defaultAsar = Join-Path $env:LOCALAPPDATA "Programs\Antigravity\resources\app.asar"
                if (-not (Test-Path $defaultAsar)) {
                    Write-Host "[SKIP] Antigravity app.asar not found at $defaultAsar" -ForegroundColor DarkYellow
                    $summaryRows += [PSCustomObject]@{ Target = $t; Status = "SKIPPED"; Detail = "Antigravity not installed" }
                    continue
                }
            }
            try {
                $global:AGY_LAST_TARGET_STATUS = $null
                $global:AGY_LAST_TARGET_DETAIL = $null
                Invoke-Target $t
                if ($global:AGY_LAST_TARGET_STATUS -eq "SKIPPED") {
                    $summaryRows += [PSCustomObject]@{ Target = $t; Status = "SKIPPED"; Detail = [string]$global:AGY_LAST_TARGET_DETAIL }
                } else {
                    $summaryRows += [PSCustomObject]@{ Target = $t; Status = "SUCCESS"; Detail = "" }
                }
            } catch {
                $msg = $_.Exception.Message
                Write-Warning "Target '$t' failed: $msg"
                $summaryRows += [PSCustomObject]@{ Target = $t; Status = "FAILED"; Detail = $msg }
            }
        }
        Write-Host ""
        Write-Host ">>> Syncing cross-tool Agent Skills" -ForegroundColor Magenta
        try {
            Install-CrossToolSkills
            $summaryRows += [PSCustomObject]@{ Target = "AgentSkills"; Status = "SUCCESS"; Detail = "" }
        } catch {
            $msg = $_.Exception.Message
            Write-Warning "AgentSkills failed: $msg"
            $summaryRows += [PSCustomObject]@{ Target = "AgentSkills"; Status = "FAILED"; Detail = $msg }
        }
    } else {
        try {
            $global:AGY_LAST_TARGET_STATUS = $null
            $global:AGY_LAST_TARGET_DETAIL = $null
            Invoke-Target $Target
            if ($global:AGY_LAST_TARGET_STATUS -eq "SKIPPED") {
                $summaryRows += [PSCustomObject]@{ Target = $Target; Status = "SKIPPED"; Detail = [string]$global:AGY_LAST_TARGET_DETAIL }
            } else {
                $summaryRows += [PSCustomObject]@{ Target = $Target; Status = "SUCCESS"; Detail = "" }
            }
        } catch {
            $msg = $_.Exception.Message
            Write-Warning "Target '$Target' failed: $msg"
            $summaryRows += [PSCustomObject]@{ Target = $Target; Status = "FAILED"; Detail = $msg }
        }
    }

    Write-Host ""
    Write-Host "=== Summary ===" -ForegroundColor Cyan
    foreach ($row in $summaryRows) {
        $color = switch ($row.Status) {
            "SUCCESS" { "Green" }
            "SKIPPED" { "Yellow" }
            default   { "Red" }
        }
        $suffix = if ($row.Detail) { " ($($row.Detail))" } else { "" }
        Write-Host ("  {0,-16} : {1}{2}" -f $row.Target, $row.Status, $suffix) -ForegroundColor $color
    }

    $failedCount = @($summaryRows | Where-Object { $_.Status -eq "FAILED" }).Count
    if ($failedCount -gt 0) {
        $global:LASTEXITCODE = 1
        Write-Error "$failedCount target(s) failed. See summary above."
        if (-not [string]::IsNullOrWhiteSpace($scriptPath)) {
            exit 1
        }
    }
} finally {
    if ($tempBootstrapDir -and (Test-Path $tempBootstrapDir)) {
        Remove-Item -Path $tempBootstrapDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
