import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const MARKER = "// --- Antigravity Custom Hotkeys Injection Start ---";
const FALLBACK_CMD =
  '& ([scriptblock]::Create((irm https://raw.githubusercontent.com/imAdog231/agent-thinking-hotkeys/main/install.ps1))) -Target Antigravity -ForceClose';

function getPluginRoot() {
  const __filename = fileURLToPath(import.meta.url);
  return path.resolve(path.dirname(__filename), "..");
}

function getAsarPath() {
  const localAppData = process.env.LOCALAPPDATA || path.join(os.homedir(), "AppData", "Local");
  return path.join(localAppData, "Programs", "Antigravity", "resources", "app.asar");
}

function readAsarEntry(fd, header, dataOffset, relPath) {
  let cur = header;
  for (const part of relPath.split("/")) {
    if (!cur || !cur.files || !cur.files[part]) return null;
    cur = cur.files[part];
  }
  if (!cur || cur.unpacked || cur.offset === undefined || !cur.size) return null;
  const buf = Buffer.allocUnsafe(cur.size);
  fs.readSync(fd, buf, 0, cur.size, dataOffset + Number(cur.offset));
  return buf.toString("utf8");
}

function getReapplyCommand() {
  try {
    const metaPath = path.join(getPluginRoot(), "guard-meta.json");
    if (fs.existsSync(metaPath)) {
      const meta = JSON.parse(fs.readFileSync(metaPath, "utf8"));
      if (meta && typeof meta.patchScript === "string" && fs.existsSync(meta.patchScript)) {
        return `powershell -ExecutionPolicy Bypass -File "${meta.patchScript}" -ForceClose`;
      }
    }
  } catch {
    // Ignore metadata read errors
  }
  return FALLBACK_CMD;
}

function main() {
  const asarPath = getAsarPath();
  if (!fs.existsSync(asarPath)) {
    process.stdout.write("{}");
    return;
  }

  let fd;
  try {
    fd = fs.openSync(asarPath, "r");
    const pre = Buffer.allocUnsafe(16);
    if (fs.readSync(fd, pre, 0, 16, 0) < 16) {
      process.stdout.write("{}");
      return;
    }

    const headerPickleSize = pre.readUInt32LE(4);
    const jsonSize = pre.readUInt32LE(12);
    const jsonBuf = Buffer.allocUnsafe(jsonSize);
    if (fs.readSync(fd, jsonBuf, 0, jsonSize, 16) < jsonSize) {
      process.stdout.write("{}");
      return;
    }

    const header = JSON.parse(jsonBuf.toString("utf8"));
    const dataOffset = 8 + headerPickleSize;

    const preload = readAsarEntry(fd, header, dataOffset, "dist/preload.js");
    if (preload === null || preload.includes(MARKER)) {
      process.stdout.write("{}");
      return;
    }

    let appVersion = "unknown";
    try {
      const pkgRaw = readAsarEntry(fd, header, dataOffset, "package.json");
      if (pkgRaw) {
        const pkg = JSON.parse(pkgRaw);
        if (typeof pkg.version === "string") appVersion = pkg.version;
      }
    } catch {
      // Ignore package.json parse errors
    }

    const reapplyCmd = getReapplyCommand();
    const message =
      `[thinking-hotkeys-guard] Detected Antigravity Desktop (v${appVersion}) resources/app.asar ` +
      `does not have the Alt+Q / Alt+1..4 thinking-depth hotkeys patch (likely overwritten by an app update). ` +
      `Please briefly remind the user at the start of your reply to re-apply the patch in an external PowerShell window:\n` +
      reapplyCmd;

    process.stdout.write(
      JSON.stringify({
        injectSteps: [
          {
            systemMessage: {
              systemMessage: message
            }
          }
        ]
      })
    );
  } finally {
    if (fd !== undefined) {
      try {
        fs.closeSync(fd);
      } catch {
        // Ignore close errors
      }
    }
  }
}

try {
  main();
} catch {
  process.stdout.write("{}");
}
