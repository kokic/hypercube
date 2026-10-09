// MoonBit produces the grid; this adapter owns only GPU textures and their cache.
export function createBiomeTints(gpu, textures) {
  const layers = [
    ...(textures.textureIndex.has("water_still")
      ? [{ kind: "water", filter: "nearest", texture: null }] : []),
    { kind: "leaf", filter: "linear", texture: null },
  ];
  const state = { originX: 0, originZ: 0, width: 1, height: 1, step: 0, valid: false };
  let previousKey = null;
  return {
    state,
    get leafTexture() { return layers.find(layer => layer.kind === "leaf")?.texture; },
    get waterTexture() { return layers.find(layer => layer.kind === "water")?.texture; },
    update(cx, cz, renderDistance) {
      const key = `${cx},${cz},${renderDistance}`;
      if (key === previousKey) return;
      const grid = window.mcBuildBiomeTintGrid(cx, cz, renderDistance);
      for (const layer of layers) {
        gpu.release(layer.texture);
        layer.texture = gpu.texturePixels(grid[layer.kind], grid.width, grid.height, layer.filter);
      }
      const { originX, originZ, width, height, step } = grid;
      Object.assign(state, { originX, originZ, width, height, step, valid: true });
      previousKey = key;
    },
    dispose() {
      for (const layer of layers) gpu.release(layer.texture);
    },
  };
}
