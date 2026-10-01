import { getShaderSource } from "virtual:mooncraft-shader";
import { createGpuRenderer } from "../../../cubical/webgpu/renderer.js";
import {
  mcMat4Ortho,
  mcMat4LookAt,
  mcMat4Mul,
} from "virtual:mooncraft-camera";
import { createBlockAtlasTexture } from "./block-textures.js";

const ICON_BASE_SIZE = 32;
const ICON_DEFAULT_CANVAS_SIZE = 256;
const ICON_FLAT_SIZE = 20;
const ICON_RENDER_SIZE = 512;
const ICON_VIEW_EYE = [1, 12 / 16, 1];
const ICON_VIEW_CENTER = [0, 0, 0];
const ICON_VIEW_UP = [0, 1, 0];

function setImageSmoothingEnabled(ctx, value) {
  ctx.mozImageSmoothingEnabled = value;
  ctx.webkitImageSmoothingEnabled = value;
  ctx.msImageSmoothingEnabled = value;
  ctx.imageSmoothingEnabled = value;
  ctx.oImageSmoothingEnabled = value;
}

function resolveTextureLayer(textures, name) {
  if (!textures || !textures.textureIndex || !textures.images) {
    throw new Error("resolveTextureLayer: textures not ready");
  }
  const index = textures.textureIndex.get(name);
  if (!Number.isInteger(index) || index < 0 || index >= textures.images.length) {
    throw new Error(`resolveTextureLayer: texture not found: ${name} (have ${textures.images.length} textures)`);
  }
  return index;
}

class ItemIconRenderer {
  constructor(canvas, gpu) {
    this.canvas = canvas;
    this.gpu = gpu;
    this.projMatrix = new Float32Array(16);
    this.viewMatrix = new Float32Array(16);
    this.mvpMatrix = new Float32Array(16);
  }

  renderItem(textures, item, width, height) {
    const gpu = this.gpu;
    if (this.texturesRef !== textures) {
      gpu.release(this.atlas);
      this.atlas = createBlockAtlasTexture(gpu, textures);
      this.texturesRef = textures;
    }
    this.canvas.width = width;
    this.canvas.height = height;
    const wsize = 0.425 + Math.SQRT2 / 4;
    mcMat4Ortho(this.projMatrix, -wsize, wsize, -wsize, wsize, -1, 5);
    mcMat4LookAt(this.viewMatrix, ICON_VIEW_EYE, ICON_VIEW_CENTER, ICON_VIEW_UP);
    mcMat4Mul(this.mvpMatrix, this.projMatrix, this.viewMatrix);
    const internalId = window.mcGetInternalIdByName(item.name);
    if (!Number.isFinite(internalId)) throw new Error(`mcGetInternalIdByName failed for ${item.name}`);
    const mesh = window.mcBuildUiItemMesh(window.mcBlocks, internalId);
    if (!mesh) throw new Error("mcBuildUiItemMesh returned null");
    const atlasUvs = new Float32Array(mesh.uvs.length);
    for (let i = 0; i < mesh.layers.length; i++) {
      const rect = textures.rectByIndex[mesh.layers[i]];
      atlasUvs[i * 2] = rect.u0 + mesh.uvs[i * 2] * (rect.u1 - rect.u0);
      atlasUvs[i * 2 + 1] = rect.v0 + mesh.uvs[i * 2 + 1] * (rect.v1 - rect.v0);
    }
    const useLeaf = item.material === "tinted_leaf";
    const data = [Float32Array.from(mesh.positions), Float32Array.from(mesh.colors), atlasUvs];
    if (!useLeaf) data.push(Float32Array.from(mesh.normals));
    const buffers = data.map(values => gpu.buffer(values));
    gpu.begin([0, 0, 0, 0]);
    gpu.draw(useLeaf ? "leaf" : "item", buffers, mesh.count, {
      mvp: this.mvpMatrix, params: [1000, 2000, 0, 0],
      tint: window.mcOakLeavesDefaultTint.slice(0, 3), material: [0, 0, 0, 1],
    }, this.atlas, undefined, { cullMode: "none" });
    gpu.end();
    for (const buffer of buffers) gpu.release(buffer);
  }
}

let sharedRenderer = null;
let initialization = null;
export function initializeItemIcons() {
  if (!initialization) initialization = (async () => {
    const canvas = document.createElement("canvas");
    const gpu = await createGpuRenderer(canvas, getShaderSource, ["item", "leaf"], { alpha: true });
    sharedRenderer = new ItemIconRenderer(canvas, gpu);
  })().catch(error => { initialization = null; throw error; });
  return initialization;
}

function getRenderer() {
  if (!sharedRenderer) throw new Error("Item renderer has not been initialized.");
  return sharedRenderer;
}

function drawItemIcon(ctx, textures, item, options = {}) {
  if (!item || !textures) {
    ctx.clearRect(0, 0, ctx.canvas.width, ctx.canvas.height);
    return;
  }
  const scale = typeof options.scale === "number" ? options.scale : 0.75;
  const offsetY = typeof options.offsetY === "number" ? options.offsetY : 0;
  const size = Math.min(ctx.canvas.width, ctx.canvas.height) * scale;
  const x = (ctx.canvas.width - size) / 2;
  const y = (ctx.canvas.height - size) / 2 + offsetY * size;
  const renderKind = item.kind === "flat" || item.shape === "torch" ? "flat" : item.kind;
  if (renderKind === "flat") {
    const layer = resolveTextureLayer(textures, item.texture?.name);
    const img = textures.images[layer];
    setImageSmoothingEnabled(ctx, false);
    ctx.clearRect(0, 0, ctx.canvas.width, ctx.canvas.height);
    ctx.drawImage(img, x, y, size, size);
    return;
  }
  const renderer = getRenderer();
  renderer.renderItem(textures, item, ICON_RENDER_SIZE, ICON_RENDER_SIZE);
  setImageSmoothingEnabled(ctx, false);
  ctx.clearRect(0, 0, ctx.canvas.width, ctx.canvas.height);
  ctx.drawImage(renderer.canvas, x, y, size, size);
}

export {
  ICON_BASE_SIZE,
  ICON_DEFAULT_CANVAS_SIZE,
  ICON_FLAT_SIZE,
  drawItemIcon,
  setImageSmoothingEnabled,
};

// Both inventory and hotbar slots must clear old contents when emptied.
export function drawItemSlot(canvas, textures, item, { alpha = true, ...options } = {}) {
  const ctx = canvas?.getContext("2d", { alpha });
  if (!ctx) return;
  if (!item) {
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    return;
  }
  drawItemIcon(ctx, textures, item, options);
}
