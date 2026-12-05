import { Config } from "@remotion/cli/config";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

// One Chrome Headless Shell per machine, in ~/.cache/remotion/chrome-headless-shell/<version>/, instead of
// Remotion's ~300 MB download into every project's node_modules/.remotion. A copy Remotion downloaded into
// this project is moved there (or dropped, when the shared one already exists) on the next run.
const sharedShells = path.join(os.homedir(), ".cache", "remotion", "chrome-headless-shell");
const localShells = path.join(process.cwd(), "node_modules", ".remotion", "chrome-headless-shell");
for (const version of fs.existsSync(localShells) ? fs.readdirSync(localShells) : []) {
  try {
    const from = path.join(localShells, version);
    const to = path.join(sharedShells, version);
    if (fs.existsSync(to)) fs.rmSync(from, { recursive: true, force: true });
    else {
      fs.mkdirSync(sharedShells, { recursive: true });
      fs.renameSync(from, to);
    }
  } catch {
    // In use by a running render, or on another drive: Remotion keeps using the local copy.
  }
}
const shellPlatform =
  process.platform === "win32" ? "win64"
  : process.platform === "darwin" ? (os.arch() === "arm64" ? "mac-arm64" : "mac-x64")
  : os.arch() === "arm64" ? "linux-arm64" : "linux64";
const sharedShell = (fs.existsSync(sharedShells) ? fs.readdirSync(sharedShells) : [])
  .sort((a, b) => b.localeCompare(a, undefined, { numeric: true }))
  .flatMap((version) => {
    const dir = path.join(sharedShells, version, shellPlatform, `chrome-headless-shell-${shellPlatform}`);
    return [path.join(dir, "headless_shell"), path.join(dir, process.platform === "win32" ? "chrome-headless-shell.exe" : "chrome-headless-shell")];
  })
  .find((candidate) => fs.existsSync(candidate));
if (sharedShell) Config.setBrowserExecutable(sharedShell);
