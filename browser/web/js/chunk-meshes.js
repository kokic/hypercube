const MESH_KINDS = ["normal", "leaf", "water", "translucent"];

// Owns GPU buffers for each chunk section.
export function createChunkMeshes(gpu, textures) {
  const chunkMeshes = new Map();
  const deleteMeshBuffers = (buffers) => {
    if (!buffers) return;
    if (buffers.positionBuffer) gpu.release(buffers.positionBuffer);
    if (buffers.colorBuffer) gpu.release(buffers.colorBuffer);
    if (buffers.uvBuffer) gpu.release(buffers.uvBuffer);
  };
  const deleteSectionBuffers = (section) => {
    for (const kind of MESH_KINDS) deleteMeshBuffers(section[kind]);
  };
  const deleteChunkMesh = (mesh) => {
    if (!mesh) return;
    if (mesh.sections instanceof Map) {
      for (const section of mesh.sections.values()) {
        deleteSectionBuffers(section);
      }
      mesh.sections.clear();
      return;
    }
    deleteSectionBuffers(mesh);
  };
  const toBuffers = (mesh) => {
    const positions = new Float32Array(mesh.positions);
    const uvs = new Float32Array(mesh.uvs);
    const layers = new Float32Array(mesh.layers);
    let colors = new Float32Array(mesh.colors ?? []);
    if (colors.length === 0 && mesh.count > 0) {
      colors = new Float32Array(mesh.count * 4);
      colors.fill(1);
    }
    if (mesh.count === 0) {
      return {
        count: 0,
        positionBuffer: null,
        colorBuffer: null,
        uvBuffer: null,
      };
    }
    // Convert tile-space UVs + tile index into absolute atlas UVs so the GPU
    // can sample the packed 2D atlas directly with a plain texture().
    const atlasUvs = new Float32Array(uvs.length);
    const rectByIndex = textures.rectByIndex;
    for (let i = 0; i < layers.length; i += 1) {
      const rect = rectByIndex[layers[i]];
      atlasUvs[i * 2] = rect.u0 + uvs[i * 2] * (rect.u1 - rect.u0);
      atlasUvs[i * 2 + 1] = rect.v0 + uvs[i * 2 + 1] * (rect.v1 - rect.v0);
    }
    const positionBuffer = gpu.buffer(positions);
    const colorBuffer = gpu.buffer(colors);
    const uvBuffer = gpu.buffer(atlasUvs);
    return {
      count: mesh.count,
      positionBuffer,
      colorBuffer,
      uvBuffer,
    };
  };
  const getOrCreateChunkMesh = (key) => {
    const prev = chunkMeshes.get(key);
    if (prev && prev.sections instanceof Map) {
      return prev;
    }
    if (prev) {
      deleteChunkMesh(prev);
    }
    const mesh = { sections: new Map() };
    chunkMeshes.set(key, mesh);
    return mesh;
  };
  const applyMeshCommand = (command) => {
    const key = command?.chunk_key;
    const mesh = command?.mesh;
    if (typeof key !== "string" ||
      !mesh?.normal || !mesh?.leaf || !mesh?.water || !mesh?.translucent) {
      throw new Error("MoonBit emitted an invalid chunk mesh command");
    }
    const chunkMesh = getOrCreateChunkMesh(key);
    const id = `${command.x},${command.y},${command.z}`;
    const prevSection = chunkMesh.sections.get(id);
    if (prevSection) {
      deleteSectionBuffers(prevSection);
    }
    chunkMesh.sections.set(id, {
      centerX: Number(command.center_x),
      centerY: Number(command.center_y),
      centerZ: Number(command.center_z),
      normal: toBuffers(mesh.normal),
      leaf: toBuffers(mesh.leaf),
      water: toBuffers(mesh.water),
      translucent: toBuffers(mesh.translucent),
    });
  };
  const uploadColors = (part, colors) => {
    if (part.count === 0) return true;
    const expected = part.count * 4;
    const arr = Float32Array.from(colors ?? []);
    if (part.count > 0 && arr.length !== expected) {
      return false;
    }
    gpu.device.queue.writeBuffer(part.colorBuffer, 0, arr);
    return true;
  };
  const applyRecolorCommand = (command) => {
    const chunkMesh = chunkMeshes.get(command?.chunk_key);
    const section = chunkMesh?.sections?.get(`${command?.x},${command?.y},${command?.z}`);
    const colors = command?.colors;
    if (!section || !colors) return false;
    return MESH_KINDS.every((kind) => uploadColors(section[kind], colors[kind]));
  };

  return {
    meshes: chunkMeshes,
    applyUpdates(update) {
      for (const key of update.evicted ?? []) {
        const mesh = chunkMeshes.get(key);
        if (mesh) deleteChunkMesh(mesh);
        chunkMeshes.delete(key);
      }
      for (const command of update.mesh_updates ?? []) {
        applyMeshCommand(command);
      }
      for (const command of update.recolors ?? []) {
        if (!applyRecolorCommand(command)) {
          console.error("[lighting] failed to apply recolor command", command);
        }
      }
    },
    dispose() {
      for (const mesh of chunkMeshes.values()) deleteChunkMesh(mesh);
      chunkMeshes.clear();
    },
  };
}
