import { downloadBlueprint } from "./blueprint-download.js";
import { pickBlueprintFile } from "./blueprint-input.js";

const mimeType = "application/json";
const extension = ".json";
const types = [{ description: "Blueprint JSON", accept: { [mimeType]: [extension] } }];

function createBlueprintFs() {
  let fileHandle = null;
  let busy = false;

  async function openBlueprint({ name, rotation, mirror }) {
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
    const result = globalThis.mcOpenBlueprint(await file.text(), rotation, mirror);
    if (!result.success) return result;
    // An input File cannot be written back. Never reuse a previous canvas's handle.
    fileHandle = handle;
    return {
      success: true,
      message: name.length > 0 ? `Opened ${name}` : "Opened blueprint",
    };
  }

  async function saveBlueprint(name) {
    if (typeof globalThis.mcExportBlueprint !== "function") {
      return { success: false, message: "Blueprint export is unavailable" };
    }
    const text = globalThis.mcExportBlueprint(name);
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

  function handleCommand(text) {
    // Command parsing is owned by MoonBit (`parseBlueprintCommand`); this layer
    // only performs the browser file-system side effect.
    const parse = globalThis.mcParseBlueprintCommand;
    if (typeof parse !== "function") {
      return null;
    }
    const command = parse(text);
    if (!command) {
      return null;
    }
    // Closing chat does not cancel file I/O. A late save must never rebind
    // an old handle after another blueprint has replaced the canvas.
    if (busy) {
      return Promise.resolve({ success: false, message: "A blueprint file operation is in progress" });
    }
    busy = true;
    const operation = command.kind === "open"
      ? openBlueprint(command)
      : saveBlueprint(command.name);
    return operation.finally(() => { busy = false; });
  }

  return { handleCommand };
}

export { createBlueprintFs };
