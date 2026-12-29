import { loadBlockTextures } from "./block-textures.js";
import { renderTestChunk } from "./world-renderer.js";
import { createSaveMenu } from "./save-manager.js";
import { createSaveWriter } from "./save-store.js";
import { initializeGlobalConstants, launchGame, launchDesigner } from "../mooncraft-browser/mooncraft-browser.js";

initializeGlobalConstants();

function randomWorldSeed() {
  if (typeof globalThis.crypto?.getRandomValues === "function") {
    const value = new Uint32Array(1);
    globalThis.crypto.getRandomValues(value);
    return value[0];
  }
  return Date.now() >>> 0;
}

function defaultInfiniteWorldHeight() {
  const height = Number(globalThis.mcInfiniteWorldDefaultHeight);
  if (!Number.isSafeInteger(height)) {
    throw new Error("Infinite world height configuration is unavailable");
  }
  return height;
}

function launchPlaySession(slot) {
  if (slot.payload !== null) {
    const saved = slot.info;
    return saved.exists && launchGame(saved.seed, saved.worldType, saved.height, slot.payload);
  }
  const height = slot.newWorldType === "Infinite"
    ? slot.newWorldHeight
    : defaultInfiniteWorldHeight();
  return Number.isSafeInteger(height) && launchGame(randomWorldSeed(), slot.newWorldType, height, "");
}

function loadBlockGltfModels() {
  return new Promise((resolve, reject) => {
    if (typeof window.mcLoadBlockGltfModels !== "function") {
      reject(new Error("mcLoadBlockGltfModels is unavailable"));
      return;
    }
    window.mcLoadBlockGltfModels((message) => {
      if (message === "") resolve();
      else reject(new Error(message));
    });
  });
}

async function bootstrap(slot) {
  const isDesigner = slot.id === null && slot.payload === null && slot.newWorldType === "Design";
  if (isDesigner) {
    launchDesigner();
  } else if (!launchPlaySession(slot)) {
    throw new Error(`Could not restore save "${slot.name}": invalid or unsupported world data`);
  }
  const textures = await loadBlockTextures();
  window.mcTextures = textures;
  await loadBlockGltfModels();
  const chunkSize = window.mcChunkSize;
  const saveWriter = isDesigner ? null : createSaveWriter(slot.id);
  let session = null;
  session = await renderTestChunk({
    blockRegistry: window.mcBlocks,
    textures,
    chunkSize,
    designer: isDesigner,
    onSaveAndQuit: async (payload) => {
      if (saveWriter) await saveWriter.enqueue(payload);
      await showSaveMenu(session);
    },
  });
}

async function showSaveMenu(session) {
  const menu = await createSaveMenu({
    onOpen: async (slot) => {
      try {
        await bootstrap(slot);
      } catch (error) {
        // Startup can fail after MoonBit publishes the encoder but before a
        // renderer exists to dispose it.
        delete window.mcEncodeGameSave;
        throw error;
      }
    },
  });
  session?.dispose();
  document.body.appendChild(menu);
}

showSaveMenu();
