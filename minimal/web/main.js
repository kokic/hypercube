import { createScene, takeMeshUpdates } from "./runtime.js";
import { createRenderer } from "./renderer.js";

try {
  const scene = createScene();
  const renderer = await createRenderer(document.querySelector("canvas"), scene.background);
  renderer.update(takeMeshUpdates(scene.world));
  window.addEventListener("pagehide", () => renderer.dispose(), { once: true });
} catch (error) {
  document.querySelector("#error").textContent = error.message;
  console.error(error);
}
