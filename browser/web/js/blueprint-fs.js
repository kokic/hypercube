// Browser File System Access API integration for blueprint authoring in the
// Design world. `/open` loads a local `.json` blueprint onto the design canvas;
// `/save` writes the canvas back to that file (or a newly picked one).

function createBlueprintFs() {
  let fileHandle = null;
  let openPath = null;

  const isSupported = () =>
    typeof globalThis.showOpenFilePicker === "function" &&
    typeof globalThis.showSaveFilePicker === "function";

  async function openBlueprint(name) {
    if (!isSupported()) {
      return { success: false, message: "File System Access API is unavailable" };
    }
    let handle;
    try {
      [handle] = await globalThis.showOpenFilePicker({
        types: [{ description: "Blueprint JSON", accept: { "application/json": [".json"] } }],
      });
    } catch (error) {
      if (error?.name === "AbortError") {
        return { success: false, message: "Open cancelled" };
      }
      throw error;
    }
    const text = await (await handle.getFile()).text();
    const result = globalThis.mcOpenBlueprint(text);
    if (!result.success) return result;
    fileHandle = handle;
    openPath = handle.name;
    return {
      success: true,
      message: name.length > 0 ? `Opened ${name}` : "Opened blueprint",
    };
  }

  async function saveBlueprint(name) {
    if (!isSupported()) {
      return { success: false, message: "File System Access API is unavailable" };
    }
    if (typeof globalThis.mcExportBlueprint !== "function") {
      return { success: false, message: "Blueprint export is unavailable" };
    }
    const text = globalThis.mcExportBlueprint(name);
    if (typeof text !== "string" || text.length === 0) {
      return { success: false, message: "Design canvas is empty" };
    }
    let handle = fileHandle;
    if (!handle) {
      handle = await globalThis.showSaveFilePicker({
        suggestedName: `${name || "blueprint"}.json`,
        types: [{ description: "Blueprint JSON", accept: { "application/json": [".json"] } }],
      });
    }
    const writable = await handle.createWritable();
    await writable.write(text);
    await writable.close();
    fileHandle = handle;
    openPath = handle.name;
    return { success: true, message: `Saved ${openPath}` };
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
    return command.kind === "open"
      ? openBlueprint(command.name)
      : saveBlueprint(command.name);
  }

  return { handleCommand };
}

export { createBlueprintFs };
