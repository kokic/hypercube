import { execFileSync } from "node:child_process";
import {
  cpSync, existsSync, lstatSync, mkdtempSync, readdirSync,
  readFileSync, renameSync, rmSync,
} from "node:fs";
import { join, sep } from "node:path";

const root = import.meta.dirname;
const release = join(root, "_build/js/release/build/kokic");
const dist = join(root, "browser/.dist");

execFileSync("moon", ["build", "--release"], { cwd: root, stdio: "inherit" });

const staging = mkdtempSync(`${dist}-`);
try {
  for (const path of ["index.html", "favicon.ico", "js", "assets"]) {
    cpSync(join(root, "browser/web", path), join(staging, path), { recursive: true });
  }
  const renderer = "cubical/webgpu/renderer.js";
  cpSync(join(root, renderer), join(staging, renderer));

  // Keep the compiler's relative module layout without publishing build metadata or minimal/.
  for (const name of ["cubical", "mooncraft", "mooncraft-browser"]) {
    const source = join(release, name);
    for (const path of readdirSync(source, { recursive: true })) {
      if (path.endsWith(".js")) cpSync(join(source, path), join(staging, name, path));
    }
  }

  // Check the browser entry and required release outputs before touching a live site.
  for (const path of [
    "js/app-main.js",
    "cubical/camera/camera.js",
    "cubical/shader/shader.js",
    "mooncraft/block/block.js",
    "mooncraft/level/level.js",
    "mooncraft-browser/mooncraft-browser.js",
  ]) {
    const input = lstatSync(join(staging, path));
    if (!input.isFile() || input.size === 0) throw new Error(`Invalid browser module: ${path}`);
  }

  publish(staging);
} finally {
  rmSync(staging, { recursive: true, force: true });
}

function publish(staging) {
  if (!existsSync(dist)) return renameSync(staging, dist);

  const previous = `${staging}.previous`;
  renameSync(dist, previous);
  let keepPrevious;
  try {
    // Only assets/ accepts uploads. Never fill missing modules from an older release.
    const assets = join(previous, "assets");
    if (existsSync(assets)) {
      cpSync(assets, join(staging, "assets"), { recursive: true, force: false });
    }
    keepPrevious = readdirSync(previous, { recursive: true }).some((path) => {
      const next = join(staging, path);
      if (!existsSync(next)) return true;
      if (!path.startsWith(`assets${sep}`)) return false;
      const old = join(previous, path);
      return lstatSync(old).isFile() && !readFileSync(old).equals(readFileSync(next));
    });
    renameSync(staging, dist);
  } catch (error) {
    renameSync(previous, dist);
    throw error;
  }
  if (keepPrevious) {
    console.warn(`Replaced assets or unpublished files retained in ${previous}`);
    return;
  }
  try {
    rmSync(previous, { recursive: true });
  } catch (error) {
    console.warn(`Published successfully but could not remove ${previous}: ${error.message}`);
  }
}
