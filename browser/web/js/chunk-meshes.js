import { createBlockBuffers } from "./block-textures.js";

const MESH_KINDS = ["normal", "leaf", "water", "translucent"];

// Owns GPU buffers for each chunk section.
export function createChunkMeshes(gpu, textures, sectionSize) {
  const half = sectionSize * 0.5;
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
  const toBuffers = (mesh, sectionOrigin) => {
    if (mesh.count === 0) {
      return {
        count: 0,
        positionBuffer: null,
        colorBuffer: null,
        uvBuffer: null,
      };
    }
    const [positionBuffer, colorBuffer, uvBuffer] = createBlockBuffers(gpu, textures, mesh);
    return {
      count: mesh.count,
      sectionOrigin,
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
    const { center_x: centerX, center_y: centerY, center_z: centerZ } = command;
    const origin = [centerX - half, centerY - half, centerZ - half];
    chunkMesh.sections.set(id, {
      centerX, centerY, centerZ,
      normal: toBuffers(mesh.normal, origin),
      leaf: toBuffers(mesh.leaf, origin),
      water: toBuffers(mesh.water, origin),
      translucent: toBuffers(mesh.translucent, origin),
    });
  };
  const uploadColors = (part, colors) => {
    if (part.count === 0) return true;
    const arr = window.mcMeshFloats(colors);
    if (arr.byteLength !== part.colorBuffer.size) {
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
