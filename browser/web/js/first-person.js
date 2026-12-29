import { createBlockBuffers } from "./block-textures.js";

export function createFirstPersonRenderer(gpu, scene, textures, atlas) {
  const buffers = new WeakMap();
  const tint = window.mcOakLeavesDefaultTint.slice(0, 3);
  const identity = new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);

  function drawArm(arm, projection, light) {
    gpu.drawGltf(arm.primitive.mesh, arm.model, identity, projection, [0, 0, 0], 3, 4,
      arm.texture, true, [1, 1, 1, 1], true, 0.5, light, false, false, false);
  }

  function drawItem({ mesh, shader, blend }, mvp, light) {
    if (!buffers.has(mesh)) buffers.set(mesh, createBlockBuffers(gpu, textures, mesh));
    gpu.draw(shader, buffers.get(mesh), mesh.count, {
      mvp, params: [3, 4], sun: [0, 0, 0, light], tint,
    }, atlas, undefined, { blend, cullMode: blend ? "back" : "none" });
  }

  return (delta, aspect) => window.mcFirstPersonFrame(scene, delta, aspect, drawArm, drawItem);
}
