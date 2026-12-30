import { loadImage } from "./asset-loader.js";
import * as Block from "../mooncraft/block/block.js";

const BLOCK_IMAGE_ROOT = "./assets/images/block";
const ITEM_IMAGE_ROOT = "./assets/images/item";
const TEXTURE_BATCH_SIZE = 6;

// Width of the self-edge border padded around each packed tile. The border is
// filled with the tile's own edge texels so that a seam sampling at the tile
// boundary picks the tile's edge color instead of a neighbor tile or a
// transparent gap (which the block shader would discard, leaving a white line).
const ATLAS_PAD = 2;

function resolveTextureUrl(name) {
  if (typeof name === "string" && name.startsWith("item/")) {
    return `${ITEM_IMAGE_ROOT}/${name.slice(5)}.png`;
  }
  return `${BLOCK_IMAGE_ROOT}/${name}.png`;
}

async function loadTiles(names) {
  const tiles = [];
  for (let i = 0; i < names.length; i += TEXTURE_BATCH_SIZE) {
    const batch = names.slice(i, i + TEXTURE_BATCH_SIZE);
    // Finish this batch before a retry and report failures in MoonBit's layer order.
    const results = await Promise.allSettled(batch.map(loadPaddedTile));
    for (const result of results) {
      if (result.status === "rejected") throw result.reason;
      tiles.push(result.value);
    }
  }
  return tiles;
}

async function loadBlockTextures() {
  const names = Block.collectTextureNames();
  const { canvas, atlasWidth, atlasHeight, rects } = packTiles(await loadTiles(names));
  const textureIndex = new Map();

  // Per-tile normalized content rects in `textureIndex` order (inset by the
  // self-edge border).
  const pixels = canvas.getContext("2d").getImageData(0, 0, atlasWidth, atlasHeight).data;
  const rgba = new Uint8Array(pixels.buffer);
  const rectByIndex = [];
  for (let i = 0; i < names.length; i += 1) {
    const name = names[i];
    textureIndex.set(name, i);
    const r = rects[i];
    const x = r.x + ATLAS_PAD;
    const y = r.y + ATLAS_PAD;
    const w = r.w - ATLAS_PAD * 2;
    const h = r.h - ATLAS_PAD * 2;
    const first = y * atlasWidth + x;
    window.mcSetHeldSprite(name, rgba, first, atlasWidth, w, h, i);
    if (!name.startsWith("item/")) {
      window.mcSetDebrisPalette(name, rgba, first, atlasWidth, w, h);
    }
    rectByIndex.push({
      x, y, w, h,
      u0: x / atlasWidth,
      v0: y / atlasHeight,
      u1: (x + w) / atlasWidth,
      v1: (y + h) / atlasHeight,
    });
  }

  return { textureIndex, atlas: canvas, rectByIndex };
}

async function loadPaddedTile(name) {
  const img = await loadImage(resolveTextureUrl(name));
  const w = img.width;
  const h = img.height;
  const canvas = document.createElement("canvas");
  canvas.width = w + ATLAS_PAD * 2;
  canvas.height = h + ATLAS_PAD * 2;
  const ctx = canvas.getContext("2d");
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
  // Source-over cannot replace an opaque padding texel with a transparent one.
  // Keep the original alpha silhouette inside the tile, including any holes.
  ctx.clearRect(ATLAS_PAD, ATLAS_PAD, w, h);
  ctx.drawImage(img, ATLAS_PAD, ATLAS_PAD);
  return canvas;
}

function packTiles(images) {
  const tiles = images.map((img, index) => ({
    img,
    index,
    w: img.width,
    h: img.height,
  }));
  tiles.sort((a, b) => b.h - a.h);

  const totalArea = tiles.reduce((sum, t) => sum + t.w * t.h, 0);
  let atlasWidth = 64;
  while (atlasWidth * atlasWidth < totalArea * 1.5) {
    atlasWidth *= 2;
  }

  const rects = new Array(images.length);
  let x = 0;
  let y = 0;
  let rowH = 0;
  for (const t of tiles) {
    if (x + t.w > atlasWidth) {
      x = 0;
      y += rowH;
      rowH = 0;
    }
    rects[t.index] = { x, y, w: t.w, h: t.h };
    x += t.w;
    rowH = Math.max(rowH, t.h);
  }
  const atlasHeight = y + rowH;

  const canvas = document.createElement("canvas");
  canvas.width = atlasWidth;
  canvas.height = atlasHeight;
  const ctx = canvas.getContext("2d");
  for (const t of tiles) {
    ctx.drawImage(t.img, rects[t.index].x, rects[t.index].y);
    t.img.width = 0; // Release the padded scratch canvas after copying it.
  }

  return { canvas, atlasWidth, atlasHeight, rects };
}

export function createBlockBuffers(gpu, textures, mesh) {
  const uvs = window.mcMeshFloats(mesh.uvs);
  const layers = window.mcMeshFloats(mesh.layers);
  for (let i = 0; i < layers.length; i++) {
    const rect = textures.rectByIndex[layers[i]];
    uvs[i * 2] = rect.u0 + uvs[i * 2] * (rect.u1 - rect.u0);
    uvs[i * 2 + 1] = rect.v0 + uvs[i * 2 + 1] * (rect.v1 - rect.v0);
  }
  return [
    gpu.buffer(window.mcMeshFloats(mesh.positions)),
    gpu.buffer(window.mcMeshFloats(mesh.colors)),
    gpu.buffer(uvs),
  ];
}

function createBlockAtlasTexture(gpu, textures) {
  return gpu.textureImage(textures.atlas);
}

export { loadBlockTextures, createBlockAtlasTexture };
