import { loadBlockTextures } from "./block-textures.js";
import { renderTestChunk } from "./world-renderer.js";
import { createSaveMenu } from "./save-manager.js";
import { createSaveWriter } from "./save-store.js";
import {
  initializeGlobalConstants,
  launchDesigner,
  launchNewGame,
} from "../mooncraft-browser/mooncraft-browser.js";

initializeGlobalConstants();

function launchPlaySession({ slot, tryLaunch }) {
  if (slot.kind === "new" && slot.seed != null) {
    // Match the UInt32 bit representation used by MoonBit when reopening a save.
    return launchNewGame(slot.seed | 0, slot.worldType, slot.height, slot.gameMode);
  }
  if (slot.kind === "saved") {
    const { seed, world_type, height } = slot.summary;
    const status = tryLaunch(seed, world_type, height);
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

async function bootstrap(opened) {
  const { slot } = opened;
  const isDesigner = slot.kind === "design";
  if (isDesigner) {
    launchDesigner();
  } else if (!launchPlaySession(opened)) {
    throw new Error(`Could not restore save "${slot.name}": invalid or unsupported world data`);
  }
  const textures = await loadBlockTextures();
  window.mcTextures = textures;
  await loadBlockGltfModels();
  const chunkSize = window.mcChunkSize;
  const saveWriter = isDesigner ? null : createSaveWriter(slot);
  let session = null;
  session = await renderTestChunk({
    blockRegistry: window.mcBlocks,
    textures,
    chunkSize,
    designer: isDesigner,
    onSaveAndQuit: async (action, payload) => {
      if (saveWriter) {
        const result = await saveWriter.enqueue(action, payload);
        if (result.kind === "conflict") return result;
      }
      try {
        await showSaveMenu(session);
        return { kind: "quit" };
      } catch (error) {
        console.error("[save-menu] failed to return to save list", error);
        return {
          kind: "menu-error",
          message: isDesigner ? "Unable to load the save list. Try exiting again."
            : action === "copy" ? "Copy saved. The save list could not load. Save and Quit will now update the copy."
            : "Saved, but the save list could not load. Try Save and Quit again.",
        };
      }
    },
  });
}

async function showSaveMenu(session) {
  const menu = await createSaveMenu({
    onOpen: async (opened) => {
      try {
        await bootstrap(opened);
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
