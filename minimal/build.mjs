import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, resolve } from "node:path";

const root = dirname(fileURLToPath(import.meta.url));
const workspace = resolve(root, "..");
const build = spawnSync("moon", ["build", "--release", "--target", "js", "minimal"], {
  cwd: workspace,
  stdio: "inherit",
});
if (build.error) throw build.error;
if (build.status !== 0) process.exit(build.status ?? 1);

const dist = resolve(root, ".dist");
mkdirSync(dist, { recursive: true });
for (const name of ["index.html", "main.js", "renderer.js"]) {
  cpSync(resolve(root, "web", name), resolve(dist, name));
}
cpSync(
  resolve(workspace, "_build/js/release/build/kokic/minimal/minimal.js"),
  resolve(dist, "runtime.js"),
);
cpSync(resolve(workspace, "cubical/webgpu/renderer.js"), resolve(dist, "gpu.js"));
console.log("Built minimal/.dist (no texture assets or npm dependencies).");
