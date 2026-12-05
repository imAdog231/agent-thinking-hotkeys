<#
.SYNOPSIS
  Patch Antigravity 2.0 (Desktop Electron App) resources\app.asar to add custom
  keyboard shortcuts for Model Selector and two-level Thinking Depth submenu.

.DESCRIPTION
  - Pure Node.js ASAR reader/patcher/writer (no external npm/asar CLI required).
  - Idempotent injection into dist/preload.js with exact SHA-256 integrity recalculation.
  - Preserves existing app.asar.bak (creates app.asar.pre-hotkeys.bak if app.asar.bak exists).
  - Default hotkeys:
      Alt+Q     -> Toggle Model Selector
      Alt+1..4  -> Hover active model row in Level 1 menu and select Low / Medium / High / Extra High

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\antigravity\patch_antigravity.ps1
  powershell -ExecutionPolicy Bypass -File .\antigravity\patch_antigravity.ps1 -ModelKey "alt+m" -Tier1Key "alt+1" -Tier2Key "alt+2" -Tier3Key "alt+3" -Tier4Key "alt+4"
  powershell -ExecutionPolicy Bypass -File .\antigravity\patch_antigravity.ps1 -Restore
#>
param(
    [string]$TargetAsar = (Join-Path $env:LOCALAPPDATA "Programs\Antigravity\resources\app.asar"),
    [string]$ModelKey = "alt+q",
    [string]$Tier1Key = "alt+1",
    [string]$Tier2Key = "alt+2",
    [string]$Tier3Key = "alt+3",
    [string]$Tier4Key = "alt+4",
    [switch]$NoLaunch,
    [switch]$ForceClose,
    [switch]$Restore,
    [switch]$ForceRestore,
    [string]$GeminiConfigDir = ""
)

$ErrorActionPreference = "Stop"

Write-Host "=== Antigravity 2.0 Custom Hotkeys Patcher ===" -ForegroundColor Cyan

if (-not (Test-Path $TargetAsar)) {
    throw "Cannot find app.asar at: $TargetAsar"
}

function Test-FileUnlocked([string]$FilePath) {
    $stream = $null
    try {
        $stream = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        return $true
    } catch {
        return $false
    } finally {
        if ($stream) { $stream.Close() }
    }
}

$defaultAsar = Join-Path $env:LOCALAPPDATA "Programs\Antigravity\resources\app.asar"
$isLiveAsar = ([System.IO.Path]::GetFullPath($TargetAsar) -ieq [System.IO.Path]::GetFullPath($defaultAsar))
$agyExe = Join-Path $env:LOCALAPPDATA "Programs\Antigravity\Antigravity.exe"

$nodeCmd = Get-Command node -ErrorAction SilentlyContinue
if (-not $nodeCmd) {
    throw "Node.js ('node') was not found in PATH. Please install Node.js (v18+) first."
}

$relaunchAfter = $false
if ($isLiveAsar) {
    $procs = Get-Process -Name "Antigravity" -ErrorAction SilentlyContinue
    if ($procs) {
        if ($ForceClose) {
            Write-Host "Closing Antigravity..." -ForegroundColor Yellow
            $procs | Stop-Process -Force -ErrorAction SilentlyContinue
            $relaunchAfter = (-not $NoLaunch)
        } else {
            Write-Host ""
            Write-Host "[!] Antigravity is currently running and locks app.asar." -ForegroundColor Yellow
            $ans = Read-Host "Close Antigravity now, apply changes, and relaunch? (Y/N)"
            if ($ans -notin @("Y", "y", "yes", "YES")) {
                Write-Host "Cancelled. Please close Antigravity manually and re-run this script." -ForegroundColor Yellow
                $global:AGY_LAST_TARGET_STATUS = "SKIPPED"
                $global:AGY_LAST_TARGET_DETAIL = "Cancelled by user (Antigravity still running)"
                return
            }
            Write-Host "Closing Antigravity..." -ForegroundColor Yellow
            $procs | Stop-Process -Force -ErrorAction SilentlyContinue
            $relaunchAfter = (-not $NoLaunch)
        }
        # Wait up to 6 seconds for processes to exit and release file locks on app.asar
        for ($w = 0; $w -lt 12; $w++) {
            Start-Sleep -Milliseconds 500
            $stillRunning = Get-Process -Name "Antigravity" -ErrorAction SilentlyContinue
            if ((-not $stillRunning) -and (Test-FileUnlocked $TargetAsar)) { break }
        }
    }
}

# Pre-flight exclusive lock verification so original app.asar is never corrupted
if (-not (Test-FileUnlocked $TargetAsar)) {
    throw "Aborting safely: '$TargetAsar' is currently locked by a running process (e.g. Antigravity.exe in the background or system tray). Close all Antigravity processes and re-run this script. Original file was NOT modified."
}

$bakOriginal = "$TargetAsar.bak"
$bakPreHotkeys = "$TargetAsar.pre-hotkeys.bak"
$metaPath = "$TargetAsar.hotkeys-meta.json"

function Get-AsarInfo([string]$AsarFile) {
    $inspectJs = @'
const fs = require("fs");
const crypto = require("crypto");
const p = process.argv[2];
const marker = "// --- Antigravity Custom Hotkeys Injection Start ---";
const fullBuf = fs.readFileSync(p);
const sha256 = crypto.createHash("sha256").update(fullBuf).digest("hex");
const headerPickleSize = fullBuf.readUInt32LE(4);
const jsonSize = fullBuf.readUInt32LE(12);
const header = JSON.parse(fullBuf.subarray(16, 16 + jsonSize).toString("utf8"));
const dataOffset = 8 + headerPickleSize;

function readEntry(relPath) {
  const parts = relPath.split("/");
  let cur = header;
  for (const part of parts) {
    if (!cur || !cur.files || !cur.files[part]) return null;
    cur = cur.files[part];
  }
  if (!cur || cur.unpacked || cur.offset === undefined) return null;
  const start = dataOffset + Number(cur.offset);
  return fullBuf.subarray(start, start + cur.size).toString("utf8");
}

const preload = readEntry("dist/preload.js") || "";
let appVersion = "";
try {
  const pkg = JSON.parse(readEntry("package.json") || "{}");
  if (typeof pkg.version === "string") appVersion = pkg.version;
} catch (_) {}

console.log(JSON.stringify({
  patched: preload.includes(marker),
  appVersion,
  sha256
}));
'@
    $tmpInspect = Join-Path $env:TEMP ("inspect_agy_asar_" + [guid]::NewGuid().ToString("N") + ".js")
    try {
        [System.IO.File]::WriteAllText($tmpInspect, $inspectJs, (New-Object System.Text.UTF8Encoding($false)))
        $out = & $nodeCmd.Source $tmpInspect $AsarFile
        if ($LASTEXITCODE -ne 0) { throw "Failed to inspect ASAR archive: $AsarFile" }
        return ($out | Out-String | ConvertFrom-Json)
    } finally {
        Remove-Item $tmpInspect -Force -ErrorAction SilentlyContinue
    }
}

function Sync-AntigravityGuardPlugin([switch]$Remove) {
    $cfgDir = $GeminiConfigDir
    if ([string]::IsNullOrWhiteSpace($cfgDir)) {
        if (-not $isLiveAsar) { return }
        $defaultCfg = Join-Path $env:USERPROFILE ".gemini\config"
        if (-not (Test-Path $defaultCfg)) { return }
        $cfgDir = $defaultCfg
    }

    $pluginName = "thinking-hotkeys-guard"
    $pluginDst = Join-Path $cfgDir ("plugins\" + $pluginName)
    $configJsonPath = Join-Path $cfgDir "config.json"

    if ($Remove) {
        if (Test-Path $pluginDst) {
            Remove-Item -Path $pluginDst -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "[OK] Removed guard plugin: $pluginDst" -ForegroundColor Green
        }
        if (Test-Path $configJsonPath) {
            $rmJs = @'
const fs = require("fs");
const cfgPath = process.argv[2];
const name = process.argv[3];
try {
  const raw = fs.readFileSync(cfgPath, "utf8").replace(/^\uFEFF/, "");
  const obj = JSON.parse(raw);
  if (obj && obj.plugins && Object.prototype.hasOwnProperty.call(obj.plugins, name)) {
    delete obj.plugins[name];
    fs.writeFileSync(cfgPath, JSON.stringify(obj, null, 2) + "\n", "utf8");
  }
} catch (_) {}
'@
            $tmpRm = Join-Path $env:TEMP ("rm_guard_cfg_" + [guid]::NewGuid().ToString("N") + ".js")
            try {
                [System.IO.File]::WriteAllText($tmpRm, $rmJs, (New-Object System.Text.UTF8Encoding($false)))
                & $nodeCmd.Source $tmpRm $configJsonPath $pluginName
            } finally {
                Remove-Item $tmpRm -Force -ErrorAction SilentlyContinue
            }
        }
        return
    }

    $guardSrc = Join-Path $PSScriptRoot "guard-plugin"
    if (-not (Test-Path $guardSrc)) { return }

    New-Item -ItemType Directory -Path (Join-Path $pluginDst "scripts") -Force | Out-Null
    Copy-Item -Path (Join-Path $guardSrc "plugin.json") -Destination (Join-Path $pluginDst "plugin.json") -Force
    Copy-Item -Path (Join-Path $guardSrc "hooks.json") -Destination (Join-Path $pluginDst "hooks.json") -Force
    Copy-Item -Path (Join-Path $guardSrc "scripts\check-hotkeys.mjs") -Destination (Join-Path $pluginDst "scripts\check-hotkeys.mjs") -Force

    $selfPath = $PSCommandPath
    $inTemp = $selfPath -and ($selfPath.StartsWith([System.IO.Path]::GetFullPath($env:TEMP), [System.StringComparison]::OrdinalIgnoreCase))
    $metaFile = Join-Path $pluginDst "guard-meta.json"
    if ($selfPath -and (-not $inTemp)) {
        $gMeta = ([ordered]@{ patchScript = $selfPath } | ConvertTo-Json -Depth 2) + "`n"
        [System.IO.File]::WriteAllText($metaFile, $gMeta, (New-Object System.Text.UTF8Encoding($false)))
    } elseif (Test-Path $metaFile) {
        Remove-Item -Path $metaFile -Force -ErrorAction SilentlyContinue
    }

    $addJs = @'
const fs = require("fs");
const cfgPath = process.argv[2];
const name = process.argv[3];
let obj = {};
if (fs.existsSync(cfgPath)) {
  const raw = fs.readFileSync(cfgPath, "utf8").replace(/^\uFEFF/, "");
  obj = JSON.parse(raw);
}
if (!obj || typeof obj !== "object") obj = {};
if (!obj.plugins || typeof obj.plugins !== "object") obj.plugins = {};
obj.plugins[name] = { enabled: true };
fs.writeFileSync(cfgPath, JSON.stringify(obj, null, 2) + "\n", "utf8");
'@
    $tmpAdd = Join-Path $env:TEMP ("add_guard_cfg_" + [guid]::NewGuid().ToString("N") + ".js")
    try {
        [System.IO.File]::WriteAllText($tmpAdd, $addJs, (New-Object System.Text.UTF8Encoding($false)))
        & $nodeCmd.Source $tmpAdd $configJsonPath $pluginName
    } finally {
        Remove-Item $tmpAdd -Force -ErrorAction SilentlyContinue
    }
    Write-Host "[OK] Installed & enabled guard plugin: $pluginDst" -ForegroundColor Green
}

$currentInfo = Get-AsarInfo $TargetAsar

if ($Restore) {
    $src = $null
    $expectedSha = $null
    $expectedVer = $null

    if (Test-Path $metaPath) {
        $meta = Get-Content -Path $metaPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $expectedVer = $meta.appVersion
        $expectedSha = $meta.originalSha256
        if ($meta.backupFile) {
            $candidate = Join-Path (Split-Path -Parent $TargetAsar) $meta.backupFile
            if (Test-Path $candidate) { $src = $candidate }
        }
    }

    if (-not $src) {
        foreach ($cand in @($bakPreHotkeys, $bakOriginal)) {
            if (Test-Path $cand) {
                $candInfo = Get-AsarInfo $cand
                if (-not $candInfo.patched) {
                    $src = $cand
                    $expectedVer = $candInfo.appVersion
                    break
                }
            }
        }
    }

    if (-not $src) {
        throw "No clean unpatched backup file found ($bakPreHotkeys or $bakOriginal)."
    }

    $bakInfo = Get-AsarInfo $src
    if ($bakInfo.patched) {
        throw "Refusing to restore: backup file '$src' is itself patched. Please use an unpatched backup."
    }
    if ($expectedSha -and ($bakInfo.sha256 -ne $expectedSha)) {
        throw "Backup integrity mismatch for '$src' (expected SHA-256 $expectedSha, got $($bakInfo.sha256))."
    }
    if ((-not $ForceRestore) -and $expectedVer -and $currentInfo.appVersion -and ($expectedVer -ne $currentInfo.appVersion)) {
        throw "Version mismatch: backup '$src' is for Antigravity v$expectedVer, but installed app.asar is v$($currentInfo.appVersion). Refusing to overwrite a newer app version with an older backup (pass -ForceRestore to override)."
    }

    Copy-Item -Path $src -Destination $TargetAsar -Force
    Write-Host "[OK] Restored $TargetAsar (v$($bakInfo.appVersion)) from $src" -ForegroundColor Green
    Sync-AntigravityGuardPlugin -Remove
    if ($relaunchAfter -and (Test-Path $agyExe)) {
        Start-Process -FilePath $agyExe
    }
    return
}

# Step 1: Safe, idempotent backup (NEVER back up an already-patched app.asar)
if ($currentInfo.patched) {
    Write-Host "[1/3] Current app.asar (v$($currentInfo.appVersion)) is already patched; preserving existing clean backup untouched." -ForegroundColor Green
} else {
    $chosenBackupPath = $null
    if (-not (Test-Path $bakOriginal)) {
        $chosenBackupPath = $bakOriginal
        Copy-Item -Path $TargetAsar -Destination $bakOriginal -Force
        Write-Host "[1/3] Created clean backup (v$($currentInfo.appVersion)): $bakOriginal" -ForegroundColor Green
    } else {
        $chosenBackupPath = $bakPreHotkeys
        Copy-Item -Path $TargetAsar -Destination $bakPreHotkeys -Force
        Write-Host "[1/3] Preserved existing app.asar.bak; created clean pre-hotkeys backup (v$($currentInfo.appVersion)): $bakPreHotkeys" -ForegroundColor Green
    }
    $metaObj = [ordered]@{
        appVersion     = $currentInfo.appVersion
        backupFile     = (Split-Path -Leaf $chosenBackupPath)
        originalSha256 = $currentInfo.sha256
    }
    $metaJson = ($metaObj | ConvertTo-Json -Depth 3) + "`n"
    [System.IO.File]::WriteAllText($metaPath, $metaJson, (New-Object System.Text.UTF8Encoding($false)))
}

# Step 2 & 3: Patch dist/preload.js inside app.asar using pure Node.js
Write-Host "[2/3] Patching dist/preload.js inside app.asar..." -ForegroundColor Cyan

$nodeScript = @'
const fs = require("fs");
const crypto = require("crypto");

const asarPath = process.argv[2];
const keyConfig = {
  model: (process.argv[3] || "alt+q").toLowerCase().trim(),
  tiers: [
    (process.argv[4] || "alt+1").toLowerCase().trim(),
    (process.argv[5] || "alt+2").toLowerCase().trim(),
    (process.argv[6] || "alt+3").toLowerCase().trim(),
    (process.argv[7] || "alt+4").toLowerCase().trim()
  ]
};

if (!asarPath) {
  console.error("Missing asarPath argument");
  process.exit(1);
}

const START_MARKER = "// --- Antigravity Custom Hotkeys Injection Start ---";
const END_MARKER = "// --- Antigravity Custom Hotkeys Injection End ---";

const INJECTED_SNIPPET = `
${START_MARKER}
;(function () {
  try {
    if (typeof window === "undefined" || typeof document === "undefined") return;
    if (window.__AGY_CUSTOM_HOTKEYS_INSTALLED__) return;
    window.__AGY_CUSTOM_HOTKEYS_INSTALLED__ = true;

    const HOTKEY_CONFIG = ${JSON.stringify(keyConfig)};

    function parseCombo(spec) {
      const parts = String(spec || "").toLowerCase().split("+").map((s) => s.trim()).filter(Boolean);
      const mods = { alt: false, ctrl: false, shift: false, meta: false };
      let key = "";
      for (const p of parts) {
        if (p === "alt" || p === "option") mods.alt = true;
        else if (p === "ctrl" || p === "control") mods.ctrl = true;
        else if (p === "shift") mods.shift = true;
        else if (p === "meta" || p === "cmd" || p === "super") mods.meta = true;
        else key = p;
      }
      let code = "";
      if (/^[a-z]$/.test(key)) code = "Key" + key.toUpperCase();
      else if (/^[0-9]$/.test(key)) code = "Digit" + key;
      else if (/^f([1-9]|1[0-2])$/.test(key)) code = key.toUpperCase();
      return { mods, key, code };
    }

    function matchesCombo(e, parsed) {
      if (!parsed || (!parsed.code && !parsed.key)) return false;
      if (Boolean(e.altKey) !== parsed.mods.alt) return false;
      if (Boolean(e.ctrlKey) !== parsed.mods.ctrl) return false;
      if (Boolean(e.shiftKey) !== parsed.mods.shift) return false;
      if (Boolean(e.metaKey) !== parsed.mods.meta) return false;
      if (parsed.code && e.code === parsed.code) return true;
      return String(e.key || "").toLowerCase() === parsed.key;
    }

    const MODEL_COMBO = parseCombo(HOTKEY_CONFIG.model);
    const TIER_COMBOS = HOTKEY_CONFIG.tiers.map(parseCombo);

    const TIERS = [
      { idx: 0, label: "Low (\\u4f4e)", rx: /^(low|minimal|\\u4f4e)$/i },
      { idx: 1, label: "Medium (\\u4e2d)", rx: /^(medium|med|\\u4e2d)$/i },
      { idx: 2, label: "High (\\u9ad8)", rx: /^(high|\\u9ad8)$/i },
      { idx: 3, label: "Extra High (\\u6975\\u9ad8)", rx: /^(extra(\\s*high)?|xhigh|max|\\u6975\\u9ad8|\\u8d85\\u9ad8)$/i }
    ];
    const ANY_TIER_RX = /^(low|minimal|medium|med|high|extra(\\s*high)?|xhigh|max|\\u4f4e|\\u4e2d|\\u9ad8|\\u6975\\u9ad8|\\u8d85\\u9ad8)$/i;
    const TRAILING_TIER_RX = /\\s*[\\(\\[\\u00b7\\-]?\\s*(extra\\s*high|xhigh|extra|high|medium|med|low|minimal|\\u6975\\u9ad8|\\u8d85\\u9ad8|\\u9ad8|\\u4e2d|\\u4f4e)\\s*[\\)\\]]?\\s*$/i;

    function showToast(msg) {
      try {
        let el = document.getElementById("__agy_hotkey_toast__");
        if (!el) {
          el = document.createElement("div");
          el.id = "__agy_hotkey_toast__";
          Object.assign(el.style, {
            position: "fixed",
            right: "18px",
            bottom: "18px",
            zIndex: "2147483647",
            padding: "7px 12px",
            borderRadius: "8px",
            background: "rgba(24, 24, 27, 0.92)",
            color: "#f4f4f5",
            fontSize: "12px",
            fontFamily: "system-ui, -apple-system, sans-serif",
            boxShadow: "0 4px 16px rgba(0,0,0,0.35)",
            border: "1px solid rgba(255,255,255,0.12)",
            pointerEvents: "none",
            transition: "opacity 0.2s ease"
          });
          document.body.appendChild(el);
        }
        el.textContent = msg;
        el.style.opacity = "1";
        clearTimeout(el.__t);
        el.__t = setTimeout(() => { el.style.opacity = "0"; }, 1300);
      } catch (_) {}
    }

    function isVisible(el) {
      if (!el || !el.getBoundingClientRect) return false;
      const style = window.getComputedStyle(el);
      if (style.display === "none" || style.visibility === "hidden" || style.opacity === "0") return false;
      const r = el.getBoundingClientRect();
      return r.width > 4 && r.height > 4;
    }

    function isExcluded(el) {
      return Boolean(el.closest && el.closest("#agy-ctx-root, [id*='meter'], [data-agy-meter]"));
    }

    function triggerClick(el) {
      if (!el) return false;
      try { el.focus({ preventScroll: true }); } catch (_) {}
      const opts = { bubbles: true, cancelable: true, view: window, button: 0, buttons: 1 };
      try { el.dispatchEvent(new PointerEvent("pointerdown", opts)); } catch (_) {}
      try { el.dispatchEvent(new MouseEvent("mousedown", opts)); } catch (_) {}
      try { el.dispatchEvent(new PointerEvent("pointerup", opts)); } catch (_) {}
      try { el.dispatchEvent(new MouseEvent("mouseup", opts)); } catch (_) {}
      try { el.click(); } catch (_) {}
      return true;
    }

    function getClickableCandidates() {
      return Array.from(document.querySelectorAll("button, [role='button'], [role='combobox'], [aria-haspopup]"))
        .filter((el) => isVisible(el) && !isExcluded(el));
    }

    function findModelButton() {
      const candidates = getClickableCandidates();
      const labelRx = /(change model|select model|toggle model selector|model selector|\\u66f4\\u6539\\u6a21\\u578b|\\u9078\\u64c7\\u6a21\\u578b|\\u5207\\u63db\\u6a21\\u578b\\u9078\\u64c7\\u5668|\\u6a21\\u578b\\u9078\\u64c7)/i;
      let scored = [];
      for (const el of candidates) {
        const rect = el.getBoundingClientRect();
        const aria = ((el.getAttribute("aria-label") || "") + " " + (el.getAttribute("title") || "")).trim();
        const text = (el.textContent || "").replace(/\\s+/g, " ").trim();
        let score = 0;
        if (labelRx.test(aria)) score += 100;
        else if (labelRx.test(text)) score += 60;
        if (/(gemini|claude|gpt|opus|sonnet|flash|neon|carbon|hydrogen|deepseek|llama|o3|o4)/i.test(text) && text.length < 60) {
          score += 50;
        }
        if (el.getAttribute("aria-haspopup") || el.getAttribute("role") === "combobox") score += 15;
        if (rect.bottom > window.innerHeight * 0.55) score += 25;
        if (score >= 60) scored.push({ el, score, bottom: rect.bottom });
      }
      scored.sort((a, b) => (b.score - a.score) || (b.bottom - a.bottom));
      return scored.length ? scored[0].el : null;
    }

    function normText(s) {
      return (s || "").replace(/\\s+/g, " ").trim().toLowerCase();
    }

    function extractBaseModelName(modelBtn) {
      let text = (modelBtn.textContent || "").replace(/\\s+/g, " ").trim();
      for (let i = 0; i < 2; i++) {
        const stripped = text.replace(TRAILING_TIER_RX, "").trim();
        if (stripped === text || !stripped) break;
        text = stripped;
      }
      return text;
    }

    function triggerHover(el, withKeyboardFallback) {
      if (!el) return;
      const r = el.getBoundingClientRect();
      const cx = r.left + r.width * 0.5;
      const cy = r.top + r.height * 0.5;
      const common = { view: window, clientX: cx, clientY: cy, screenX: cx, screenY: cy };
      const pBub = Object.assign({ bubbles: true, cancelable: true, pointerType: "mouse", isPrimary: true }, common);
      const pNoBub = Object.assign({ bubbles: false, cancelable: false, pointerType: "mouse", isPrimary: true }, common);
      const mBub = Object.assign({ bubbles: true, cancelable: true }, common);
      const mNoBub = Object.assign({ bubbles: false, cancelable: false }, common);
      const pMove = Object.assign({}, pBub, { clientX: cx + 2, screenX: cx + 2 });
      const mMove = Object.assign({}, mBub, { clientX: cx + 2, screenX: cx + 2 });

      try { el.dispatchEvent(new PointerEvent("pointerenter", pNoBub)); } catch (_) {}
      try { el.dispatchEvent(new PointerEvent("pointerover", pBub)); } catch (_) {}
      try { el.dispatchEvent(new PointerEvent("pointermove", pMove)); } catch (_) {}
      try { el.dispatchEvent(new MouseEvent("mouseenter", mNoBub)); } catch (_) {}
      try { el.dispatchEvent(new MouseEvent("mouseover", mBub)); } catch (_) {}
      try { el.dispatchEvent(new MouseEvent("mousemove", mMove)); } catch (_) {}

      if (withKeyboardFallback) {
        try { el.focus({ preventScroll: true }); } catch (_) {}
        try {
          el.dispatchEvent(new KeyboardEvent("keydown", {
            key: "ArrowRight", code: "ArrowRight", keyCode: 39, which: 39, bubbles: true, cancelable: true
          }));
        } catch (_) {}
      }
    }

    function getOpenPopupContainers() {
      const sel = [
        "[role='menu']",
        "[role='listbox']",
        "[role='radiogroup']",
        "[data-radix-popper-content-wrapper]",
        "[data-radix-menu-content]",
        "[data-state='open'][role='dialog']"
      ].join(", ");
      return Array.from(document.querySelectorAll(sel)).filter((el) => isVisible(el) && !isExcluded(el));
    }

    function getMenuItemsInContainer(container) {
      if (!container) return [];
      const sel = "[role='menuitem'], [role='menuitemradio'], [role='option'], [role='radio'], [data-radix-collection-item], button, li";
      const raw = Array.from(container.querySelectorAll(sel)).filter((el) => isVisible(el) && !isExcluded(el));
      return raw.filter((el) => !raw.some((other) => other !== el && el.contains(other)));
    }

    function getAllOpenMenuItems() {
      const containers = getOpenPopupContainers();
      const set = new Set();
      for (const c of containers) {
        for (const item of getMenuItemsInContainer(c)) set.add(item);
      }
      return Array.from(set);
    }

    function getItemPrimaryText(el) {
      const raw = (el.textContent || "").trim();
      const firstLine = raw.split(/\\r?\\n/).map((s) => s.trim()).filter(Boolean)[0] || "";
      return { raw: raw.replace(/\\s+/g, " ").trim(), firstLine };
    }

    function isTierItem(el, rx) {
      const { raw, firstLine } = getItemPrimaryText(el);
      const aria = (el.getAttribute("aria-label") || "").trim();
      if (rx.test(raw) || rx.test(firstLine) || rx.test(aria)) return true;
      const head = firstLine.split(/[\\u00b7\\-\\(]/)[0].trim();
      if (head && rx.test(head) && raw.length < 80) return true;
      return false;
    }

    function findTierItemInSubmenu(tier) {
      const containers = getOpenPopupContainers().slice().reverse();
      for (const c of containers) {
        const items = getMenuItemsInContainer(c);
        const tierItems = items.filter((el) => isTierItem(el, ANY_TIER_RX));
        if (tierItems.length >= 2) {
          const exact = tierItems.find((el) => isTierItem(el, tier.rx));
          return { foundSubmenu: true, target: exact || null };
        }
      }
      const allItems = getAllOpenMenuItems();
      const allTierItems = allItems.filter((el) => isTierItem(el, ANY_TIER_RX));
      if (allTierItems.length >= 2) {
        const exact = allTierItems.find((el) => isTierItem(el, tier.rx));
        return { foundSubmenu: true, target: exact || null };
      }
      return { foundSubmenu: false, target: null };
    }

    function findCurrentModelRow(baseModelName) {
      const targetNorm = normText(baseModelName);
      const items = getAllOpenMenuItems();
      if (!items.length) return null;
      let scored = [];
      for (const el of items) {
        if (isTierItem(el, ANY_TIER_RX)) continue;
        const { raw, firstLine } = getItemPrimaryText(el);
        const rawNorm = normText(raw);
        const lineNorm = normText(firstLine);
        if (!rawNorm) continue;
        let score = 0;
        if (targetNorm) {
          if (lineNorm === targetNorm || rawNorm === targetNorm) score += 140;
          else if (lineNorm.startsWith(targetNorm) || rawNorm.startsWith(targetNorm)) score += 110;
          else if (rawNorm.includes(targetNorm)) score += 90;
          else if (lineNorm.length >= 4 && targetNorm.includes(lineNorm)) score += 75;
        }
        if (el.getAttribute("aria-haspopup") === "menu" || el.hasAttribute("data-radix-menu-subtrigger") || el.hasAttribute("aria-expanded")) {
          score += 25;
        }
        if (el.getAttribute("aria-checked") === "true" || el.getAttribute("aria-selected") === "true" || el.getAttribute("data-state") === "checked") {
          score += 30;
        }
        if (score >= 70) scored.push({ el, score });
      }
      scored.sort((a, b) => b.score - a.score);
      return scored.length ? scored[0].el : null;
    }

    function closePopups() {
      try {
        const opts = { key: "Escape", code: "Escape", keyCode: 27, which: 27, bubbles: true, cancelable: true };
        const targets = [document.activeElement, document.body, document];
        for (let n = 0; n < 2; n++) {
          for (const t of targets) {
            if (!t || !t.dispatchEvent) continue;
            try { t.dispatchEvent(new KeyboardEvent("keydown", opts)); } catch (_) {}
            try { t.dispatchEvent(new KeyboardEvent("keyup", opts)); } catch (_) {}
          }
        }
      } catch (_) {}
    }

    let __agyThinkingRunId = 0;
    function selectThinkingTier(tierIndex) {
      const tier = TIERS[tierIndex];
      if (!tier) return;
      const runId = ++__agyThinkingRunId;

      const modelBtn = findModelButton();
      if (!modelBtn) {
        showToast("Antigravity Hotkeys: Model button not found");
        return;
      }

      const baseModelName = extractBaseModelName(modelBtn);
      if (getOpenPopupContainers().length === 0) {
        triggerClick(modelBtn);
      }

      let l1Attempts = 0;
      const waitLevel1 = () => {
        if (runId !== __agyThinkingRunId) return;

        const earlyCheck = findTierItemInSubmenu(tier);
        if (earlyCheck.foundSubmenu) {
          if (earlyCheck.target) {
            triggerClick(earlyCheck.target);
            showToast("Thinking: " + tier.label);
          } else {
            closePopups();
            showToast("Thinking: " + tier.label + " unavailable for this model");
          }
          return;
        }

        const modelRow = findCurrentModelRow(baseModelName);
        if (modelRow) {
          triggerHover(modelRow, false);

          let l2Attempts = 0;
          let sentKbFallback = false;
          const waitLevel2 = () => {
            if (runId !== __agyThinkingRunId) return;
            const res = findTierItemInSubmenu(tier);
            if (res.foundSubmenu) {
              if (res.target) {
                triggerClick(res.target);
                showToast("Thinking: " + tier.label);
              } else {
                closePopups();
                showToast("Thinking: " + tier.label + " unavailable for this model");
              }
              return;
            }
            l2Attempts++;
            if (l2Attempts === 5 && !sentKbFallback) {
              sentKbFallback = true;
              triggerHover(modelRow, true);
            } else if (l2Attempts % 4 === 0) {
              triggerHover(modelRow, false);
            }
            if (l2Attempts < 28) {
              setTimeout(waitLevel2, 25);
            } else {
              closePopups();
              showToast("No thinking depth options for " + baseModelName);
            }
          };
          setTimeout(waitLevel2, 35);
          return;
        }

        l1Attempts++;
        if (l1Attempts < 20) {
          setTimeout(waitLevel1, 25);
        } else {
          closePopups();
          showToast("Model row not found: " + (baseModelName || "(unknown)"));
        }
      };

      setTimeout(waitLevel1, 40);
    }

    window.addEventListener("keydown", function (e) {
      if (matchesCombo(e, MODEL_COMBO)) {
        const btn = findModelButton();
        if (btn) {
          e.preventDefault();
          e.stopPropagation();
          triggerClick(btn);
          showToast("Model Selector");
        }
        return;
      }
      for (let i = 0; i < TIER_COMBOS.length; i++) {
        if (matchesCombo(e, TIER_COMBOS[i])) {
          e.preventDefault();
          e.stopPropagation();
          selectThinkingTier(i);
          return;
        }
      }
    }, true);
  } catch (err) {
    if (typeof console !== "undefined" && console.warn) {
      console.warn("[AGY-Hotkeys] Injection Error:", err);
    }
  }
})();
${END_MARKER}
`;

// --- Pure Node.js ASAR Reader / Patcher / Writer ---
const fd = fs.openSync(asarPath, "r");
const prefix = Buffer.alloc(16);
fs.readSync(fd, prefix, 0, 16, 0);
const headerPickleSize = prefix.readUInt32LE(4);
const jsonSize = prefix.readUInt32LE(12);
const headerBuf = Buffer.alloc(jsonSize);
fs.readSync(fd, headerBuf, 0, jsonSize, 16);
const header = JSON.parse(headerBuf.toString("utf8"));
const dataOffset = 8 + headerPickleSize;

const targetNode = header?.files?.dist?.files?.["preload.js"];
if (!targetNode || targetNode.unpacked) {
  fs.closeSync(fd);
  console.error("Could not locate packed dist/preload.js inside app.asar");
  process.exit(1);
}

const origPreloadBuf = Buffer.alloc(targetNode.size);
fs.readSync(fd, origPreloadBuf, 0, targetNode.size, dataOffset + Number(targetNode.offset));
let preloadText = origPreloadBuf.toString("utf8");

const startIdx = preloadText.indexOf(START_MARKER);
const endIdx = preloadText.indexOf(END_MARKER);
if (startIdx !== -1 && endIdx !== -1 && endIdx > startIdx) {
  preloadText = preloadText.slice(0, startIdx).trimEnd() + "\n" + preloadText.slice(endIdx + END_MARKER.length).trimStart();
}
const patchedPreloadBuf = Buffer.from(preloadText.trimEnd() + "\n" + INJECTED_SNIPPET.trim() + "\n", "utf8");

function computeIntegrity(buf, blockSize = 4194304) {
  const hash = crypto.createHash("sha256").update(buf).digest("hex");
  const blocks = [];
  for (let off = 0; off < buf.length; off += blockSize) {
    const end = Math.min(off + blockSize, buf.length);
    blocks.push(crypto.createHash("sha256").update(buf.subarray(off, end)).digest("hex"));
  }
  if (blocks.length === 0) {
    blocks.push(crypto.createHash("sha256").update(Buffer.alloc(0)).digest("hex"));
  }
  return { algorithm: "SHA256", hash, blockSize, blocks };
}

const fileChunks = [];
let nextOffset = 0;

function rebuildNode(node, relPath) {
  if (node.files) {
    for (const [name, child] of Object.entries(node.files)) {
      const childPath = relPath ? `${relPath}/${name}` : name;
      rebuildNode(child, childPath);
    }
    return;
  }
  if (node.unpacked || node.link !== undefined) return;
  let buf;
  if (relPath === "dist/preload.js") {
    buf = patchedPreloadBuf;
    node.size = buf.length;
    if (node.integrity) {
      node.integrity = computeIntegrity(buf, node.integrity.blockSize || 4194304);
    }
  } else {
    buf = Buffer.alloc(node.size);
    if (node.size > 0) {
      fs.readSync(fd, buf, 0, node.size, dataOffset + Number(node.offset));
    }
  }
  node.offset = String(nextOffset);
  nextOffset += buf.length;
  fileChunks.push(buf);
}

rebuildNode(header, "");
fs.closeSync(fd);

const newJsonBuf = Buffer.from(JSON.stringify(header), "utf8");
const padLen = (4 - (newJsonBuf.length % 4)) % 4;
const alignedJsonLen = newJsonBuf.length + padLen;
const outPrefix = Buffer.alloc(16);
outPrefix.writeUInt32LE(4, 0);
outPrefix.writeUInt32LE(8 + alignedJsonLen, 4);
outPrefix.writeUInt32LE(4 + alignedJsonLen, 8);
outPrefix.writeUInt32LE(newJsonBuf.length, 12);

const tmpPath = asarPath + ".tmp";
const outFd = fs.openSync(tmpPath, "w");
try {
  fs.writeSync(outFd, outPrefix);
  fs.writeSync(outFd, newJsonBuf);
  if (padLen > 0) fs.writeSync(outFd, Buffer.alloc(padLen));
  for (const chunk of fileChunks) {
    if (chunk.length > 0) fs.writeSync(outFd, chunk);
  }
} finally {
  fs.closeSync(outFd);
}

try {
  fs.renameSync(tmpPath, asarPath);
} catch (err) {
  try { fs.unlinkSync(tmpPath); } catch (_) {}
  console.error("Failed to replace app.asar (file may be locked by a running process):", err.message);
  process.exit(1);
}
console.log("Patched dist/preload.js successfully. New size:", patchedPreloadBuf.length, "bytes.");
'@

$tmpJs = Join-Path $env:TEMP ("patch_agy_hotkeys_" + [guid]::NewGuid().ToString("N") + ".js")
try {
    [System.IO.File]::WriteAllText($tmpJs, $nodeScript, (New-Object System.Text.UTF8Encoding($false)))
    & $nodeCmd.Source $tmpJs $TargetAsar $ModelKey $Tier1Key $Tier2Key $Tier3Key $Tier4Key
    if ($LASTEXITCODE -ne 0) {
        throw "Node.js ASAR patcher exited with code $LASTEXITCODE"
    }
} finally {
    Remove-Item $tmpJs -Force -ErrorAction SilentlyContinue
}

Write-Host "[3/3] Repacked app.asar successfully!" -ForegroundColor Green
Sync-AntigravityGuardPlugin
Write-Host ""
Write-Host "Hotkeys enabled:" -ForegroundColor Cyan
Write-Host "  $ModelKey -> Toggle Model Selector"
Write-Host "  $Tier1Key / $Tier2Key / $Tier3Key / $Tier4Key -> Thinking Depth (Low / Medium / High / Extra High)"
Write-Host ""

if ($relaunchAfter -and (Test-Path $agyExe)) {
    Write-Host "Relaunching Antigravity..." -ForegroundColor Cyan
    Start-Process -FilePath $agyExe
}
