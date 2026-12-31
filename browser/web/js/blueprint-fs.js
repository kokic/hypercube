import { downloadBlueprint } from "./blueprint-download.js";
import { pickBlueprintFile } from "./blueprint-input.js";

const mimeType = "application/json";
const extension = ".json";
const types = [{ description: "Blueprint JSON", accept: { [mimeType]: [extension] } }];

function createBlueprintFs() {
  let fileHandle = null;
  let busy = false;

  async function openBlueprint(name, place) {
    let handle = null;
    let file;
    if (typeof globalThis.showOpenFilePicker === "function") {
      try {
        [handle] = await globalThis.showOpenFilePicker({ types });
      } catch (error) {
        if (error?.name !== "AbortError") throw error;
        return { success: false, message: "Open cancelled" };
      }
      file = await handle.getFile();
    } else {
      file = await pickBlueprintFile(`${extension},${mimeType}`);
      if (!file) return { success: false, message: "Open cancelled" };
    }
    const result = place(await file.text());
    if (!result.success) return result;
    // An input File cannot be written back. Never reuse a previous canvas's handle.
    fileHandle = handle;
    return {
      success: true,
      message: name.length > 0 ? `Opened ${name}` : "Opened blueprint",
    };
  }

  async function saveBlueprint(name, capture) {
    if (typeof capture !== "function") {
      return { success: false, message: "Blueprint export is unavailable" };
    }
    const text = capture();
    if (typeof text !== "string" || text.length === 0) {
      return { success: false, message: "Design canvas is empty" };
    }
    let handle = fileHandle;
    if (!handle) {
      const suggestedName = `${name || "blueprint"}${extension}`;
      if (typeof globalThis.showSaveFilePicker !== "function") {
        downloadBlueprint(suggestedName, new Blob([text], { type: mimeType }));
        return { success: true, message: `Download requested: ${suggestedName}` };
      }
      try {
        handle = await globalThis.showSaveFilePicker({ suggestedName, types });
      } catch (error) {
        if (error?.name !== "AbortError") throw error;
        return { success: false, message: "Save cancelled" };
      }
    }
    const writable = await handle.createWritable();
    await writable.write(text);
    await writable.close();
    fileHandle = handle;
    return { success: true, message: `Saved ${handle.name}` };
  }

  // Closing chat does not cancel file I/O. A late save must never rebind
  // an old handle after another blueprint has replaced the canvas.
  function exclusive(operation) {
    return async (name, action) => {
      if (busy) {
        return { success: false, message: "A blueprint file operation is in progress" };
      }
      busy = true;
      try {
        return await operation(name, action);
      } finally {
        busy = false;
      }
    };
  }

  const open = exclusive(openBlueprint);
  const save = exclusive(saveBlueprint);
  function handleCommand(text) {
    return globalThis.mcDispatchBlueprintCommand(text, open, save);
  }

  return { handleCommand };
}

export { createBlueprintFs };
