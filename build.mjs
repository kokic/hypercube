import { execFileSync } from "node:child_process";
import { cpSync, existsSync, mkdtempSync, readdirSync, renameSync, rmSync } from "node:fs";
import { join } from "node:path";

const root = import.meta.dirname;
const release = join(root, "_build/js/release/build/kokic");
const dist = join(root, "browser/.dist");

execFileSync("moon", ["build", "--release"], { cwd: root, stdio: "inherit" });

const staging = mkdtempSync(`${dist}-`);
const previous = `${staging}.previous`;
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

  const replacing = existsSync(dist);
  if (replacing) {
    // Local serving allows uploads into assets/. Preserve files not supplied by this build.
    cpSync(dist, staging, { recursive: true, force: false });
    renameSync(dist, previous);
  }
  try {
    renameSync(staging, dist);
  } catch (error) {
    if (replacing) renameSync(previous, dist);
    throw error;
  }
  if (replacing) {
    try {
      rmSync(previous, { recursive: true });
    } catch (error) {
      console.warn(`Published successfully but could not remove ${previous}: ${error.message}`);
    }
  }
} finally {
  rmSync(staging, { recursive: true, force: true });
}
