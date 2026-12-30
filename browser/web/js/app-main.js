import { loadBlockTextures } from "./block-textures.js";
import { renderTestChunk } from "./world-renderer.js";
import { createSaveMenu } from "./save-manager.js";
import { createSaveWriter } from "./save-store.js";
import {
  initializeGlobalConstants,
  launchDesigner,
  launchNewGame,
  tryLaunchSavedGame,
} from "../mooncraft-browser/mooncraft-browser.js";

initializeGlobalConstants();

function randomWorldSeed() {
  if (typeof globalThis.crypto?.getRandomValues === "function") {
    const value = new Uint32Array(1);
    globalThis.crypto.getRandomValues(value);
    return value[0];
  }
  return Date.now() >>> 0;
}

function launchPlaySession(slot) {
  if (slot.kind === "new") {
    const seed = slot.seed === null ? randomWorldSeed() : slot.seed;
    // Match the UInt32 bit representation used by MoonBit when reopening a save.
    return launchNewGame(seed | 0, slot.worldType, slot.height, slot.gameMode);
  }
  if (slot.kind === "saved") {
    const { seed, world_type, height } = slot.summary;
    const status = tryLaunchSavedGame(seed, world_type, height, slot.payload);
    if (status === "no-safe-position") {
      throw new Error(`Could not restore save "${slot.name}": no safe position nearby. The save was not changed.`);
    }
    return status === "started";
  }
  return false;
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
  const isDesigner = slot.kind === "design";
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
