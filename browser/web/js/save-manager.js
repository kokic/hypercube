import {
  createSaveSlot,
  deleteSaveSlot,
  listSaveSlots,
  openSaveSlot,
  slotActivityTime,
} from "./save-store.js";
import { getStartingGameModes, parseWorldSeed } from "../mooncraft-browser/mooncraft-browser.js";
import {
  getWorldTypeNames,
  defaultWorldTypeName,
  isWorldTypeName,
  normalizeInfiniteWorldHeight,
} from "../mooncraft/level/level.js";

function infiniteWorldHeightConfig() {
  const min = Number(globalThis.mcInfiniteWorldMinHeight);
  const max = Number(globalThis.mcInfiniteWorldMaxHeight);
  const defaultHeight = Number(globalThis.mcInfiniteWorldDefaultHeight);
  if (!Number.isSafeInteger(min) || !Number.isSafeInteger(max) ||
    !Number.isSafeInteger(defaultHeight) || min > max ||
    defaultHeight < min || defaultHeight > max) {
    throw new Error("Infinite world height configuration is unavailable");
  }
  return { min, max, defaultHeight };
}

function selectedInfiniteWorldHeight(input, config) {
  const height = Number(input.value);
  // Range normalization is owned by MoonBit (`normalizeInfiniteWorldHeight`).
  return Number.isSafeInteger(height)
    ? normalizeInfiniteWorldHeight(height)
    : config.defaultHeight;
}

function formatDate(timestamp) {
  const date = new Date(timestamp);
  if (!Number.isFinite(date.getTime())) return "Never saved";
  return new Intl.DateTimeFormat(undefined, {
    dateStyle: "medium",
    timeStyle: "short",
  }).format(date);
}

function gameModeLabel(mode) {
  return mode.charAt(0).toUpperCase() + mode.slice(1);
}

// MoonBit exposes parsed UInt32 values as signed JS bit patterns.
function unsignedSeed(bits) {
  return bits >>> 0;
}

function describeWorld(worldType, height, mode, seed) {
  const parts = [worldType, mode];
  if (seed != null) parts.push(`Seed ${seed}`);
  if (worldType === "Infinite") parts.push(`Height ${height}`);
  return parts.join(" · ");
}

function createButton(label, className, onClick) {
  const button = document.createElement("button");
  button.type = "button";
  button.className = className;
  button.textContent = label;
  button.addEventListener("click", onClick);
  // Restoring focus after a failed launch must not retrigger a held Enter key.
  button.addEventListener("keydown", (event) => {
    if (event.key === "Enter" && event.repeat && !event.isComposing) event.preventDefault();
  });
  return button;
}

function createSaveRow(slot, onOpen, onDelete) {
  const row = document.createElement("article");
  row.className = "mc-save-row";

  const body = document.createElement("div");
  body.className = "mc-save-body";

  const title = document.createElement("h2");
  title.textContent = slot.name;

  const meta = document.createElement("p");
  meta.className = "mc-save-meta";
  const details = document.createElement("p");
  details.className = "mc-save-details";
  const date = formatDate(slotActivityTime(slot));
  if (slot.kind === "saved") {
    const { world_type, game_mode, height, seed, block_delta_count } = slot.summary;
    meta.textContent = describeWorld(world_type, height, gameModeLabel(game_mode), unsignedSeed(seed));
    details.textContent = `${block_delta_count} edited blocks · ${date}`;
  } else if (slot.kind === "new") {
    meta.textContent = describeWorld(slot.worldType, slot.height, "New world", slot.seed);
    details.textContent = `0 edited blocks · ${date}`;
  } else {
    meta.textContent = "Unsupported or invalid save";
    details.textContent = date;
  }

  body.append(title, meta, details);

  const actions = document.createElement("div");
  actions.className = "mc-save-actions";
  const open = createButton("Open", "mc-save-open", onOpen);
  const remove = createButton("Delete", "mc-save-delete", onDelete);
  for (const button of [open, remove]) {
    button.setAttribute("aria-label", `${button.textContent} ${slot.name}`);
    actions.append(button);
  }

  row.append(body, actions);
  return { row, open };
}

function installStyles() {
  if (document.getElementById("mc-save-menu-style")) return;
  const style = document.createElement("style");
  style.id = "mc-save-menu-style";
  style.textContent = `
    :root {
      color-scheme: dark;
      font-family: Inter, ui-sans-serif, system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
      background: #101419;
      color: #eef3f2;
    }

    body {
      margin: 0;
      min-width: 320px;
      background: #101419;
    }

    .mc-save-menu {
      min-height: 100vh;
      display: grid;
      grid-template-rows: auto 1fr;
      background:
        linear-gradient(rgba(16, 20, 25, 0.86), rgba(16, 20, 25, 0.92)),
        url("./assets/images/block/grass_side_carried.png");
      background-size: auto, 96px 96px;
    }

    .mc-save-header {
      padding: 28px clamp(18px, 5vw, 56px) 18px;
      border-bottom: 1px solid rgba(255, 255, 255, 0.11);
      background: rgba(13, 17, 22, 0.78);
      backdrop-filter: blur(10px);
    }

    .mc-save-title {
      margin: 0;
      font-size: clamp(30px, 5vw, 56px);
      line-height: 1;
      font-weight: 800;
      letter-spacing: 0;
    }

    .mc-save-subtitle {
      margin: 10px 0 0;
      max-width: 680px;
      color: #aebcba;
      font-size: 15px;
      line-height: 1.5;
    }

    .mc-save-content {
      width: min(920px, calc(100vw - 32px));
      margin: 0 auto;
      padding: 22px 0 34px;
    }

    .mc-save-toolbar {
      display: flex;
      justify-content: space-between;
      gap: 12px;
      align-items: center;
      margin-bottom: 14px;
    }

    .mc-save-count {
      color: #aebcba;
      font-size: 14px;
    }

    .mc-save-new,
    .mc-save-open,
    .mc-save-delete {
      min-height: 38px;
      border: 1px solid rgba(255, 255, 255, 0.16);
      border-radius: 6px;
      padding: 0 15px;
      color: #f6fbfa;
      background: rgba(255, 255, 255, 0.08);
      font: inherit;
      font-size: 14px;
      cursor: pointer;
    }

    .mc-save-new,
    .mc-save-open {
      background: #2f7d58;
      border-color: #49a36f;
    }

    .mc-save-world-type,
    .mc-save-game-mode {
      min-height: 38px;
      border: 1px solid rgba(255, 255, 255, 0.16);
      border-radius: 6px;
      padding: 0 12px;
      color: #f6fbfa;
      background: rgba(255, 255, 255, 0.08);
      font: inherit;
      font-size: 14px;
      cursor: pointer;
      outline: none;
    }

    .mc-save-controls:not([hidden]) {
      display: flex;
      flex-wrap: wrap;
      gap: 10px;
      align-items: center;
    }

    .mc-save-controls + .mc-save-controls {
      margin-top: 10px;
    }

    .mc-save-controls label {
      font-size: 14px;
      white-space: nowrap;
    }

    .mc-save-world-seed,
    .mc-save-world-height {
      width: 88px;
      min-height: 38px;
      box-sizing: border-box;
      border: 1px solid rgba(255, 255, 255, 0.16);
      border-radius: 6px;
      padding: 0 10px;
      color: #f6fbfa;
      background: rgba(255, 255, 255, 0.08);
      font: inherit;
      font-size: 14px;
      outline: none;
    }

    .mc-save-world-seed {
      width: 120px;
    }

    .mc-save-world-seed:focus,
    .mc-save-world-height:focus,
    .mc-save-world-type:focus,
    .mc-save-game-mode:focus {
      border-color: #49a36f;
    }

    .mc-save-world-seed[aria-invalid] {
      border-color: #ff7c7c;
    }

    .mc-save-seed-error:not(:empty) {
      margin-top: 6px;
      color: #ffd8d8;
      font-size: 14px;
    }

    .mc-save-world-type option,
    .mc-save-game-mode option {
      background: #1a2129;
      color: #f6fbfa;
    }

    .mc-save-delete {
      color: #ffd8d8;
      background: rgba(142, 39, 39, 0.44);
      border-color: rgba(255, 124, 124, 0.32);
    }

    .mc-save-list {
      display: grid;
      gap: 10px;
    }

    .mc-save-row {
      display: grid;
      grid-template-columns: 1fr auto;
      gap: 18px;
      align-items: center;
      padding: 16px;
      border: 1px solid rgba(255, 255, 255, 0.13);
      border-radius: 8px;
      background: rgba(19, 25, 31, 0.9);
      box-shadow: 0 10px 32px rgba(0, 0, 0, 0.22);
    }

    .mc-save-body h2 {
      margin: 0;
      font-size: 19px;
      line-height: 1.25;
      letter-spacing: 0;
    }

    .mc-save-meta,
    .mc-save-details,
    .mc-save-empty {
      margin: 6px 0 0;
      color: #aebcba;
      font-size: 14px;
      line-height: 1.45;
    }

    .mc-save-resource-hint {
      margin: 0 0 14px;
    }

    .mc-save-actions {
      display: flex;
      gap: 8px;
      align-items: center;
    }

    .mc-save-empty {
      padding: 24px 0;
    }

    @media (max-width: 620px) {
      .mc-save-toolbar,
      .mc-save-row {
        grid-template-columns: 1fr;
      }

      .mc-save-toolbar,
      .mc-save-actions {
        align-items: stretch;
        flex-direction: column;
      }

      .mc-save-new,
      .mc-save-open,
      .mc-save-delete {
        width: 100%;
      }
    }
  `;
  document.head.appendChild(style);
}

function survivalResourceHint(worldType) {
  if (worldType === "Flat") {
    return "Flat has no trees, water or ores. Try Infinite or Finite for Survival.";
  }
  if (worldType === "PreClassic") {
    return "PreClassic has no ores or regular stone. Try Infinite or Finite for more resources.";
  }
  return "Explore for trees, water, ores and wildlife.";
}

function usesWorldSeed(worldType) {
  return worldType === "Infinite" || worldType === "Finite" || worldType === "PreClassic";
}

function createWorldControls(onCreate) {
  const toolbarRight = document.createElement("div");
  const controls = document.createElement("div");
  const terrain = document.createElement("div");
  controls.className = "mc-save-controls";
  terrain.className = "mc-save-controls";
  const heightConfig = infiniteWorldHeightConfig();

  const worldTypeSelect = document.createElement("select");
  worldTypeSelect.className = "mc-save-world-type";
  worldTypeSelect.setAttribute("aria-label", "World type");
  const worldTypes = getWorldTypeNames();
  for (const wt of worldTypes.length > 0 ? worldTypes : [defaultWorldTypeName()]) {
    const option = document.createElement("option");
    option.value = wt;
    option.textContent = wt;
    worldTypeSelect.append(option);
  }

  const seedLabel = document.createElement("label");
  const seedInput = document.createElement("input");
  seedInput.className = "mc-save-world-seed";
  seedInput.type = "text";
  seedInput.inputMode = "numeric";
  seedInput.placeholder = "Random";
  seedLabel.append("Seed ", seedInput);

  const seedError = document.createElement("div");
  seedError.className = "mc-save-seed-error";
  seedError.id = "mc-save-seed-error";
  seedError.setAttribute("role", "alert");
  seedInput.setAttribute("aria-describedby", seedError.id);
  const clearSeedError = () => {
    seedInput.removeAttribute("aria-invalid");
    seedError.textContent = "";
  };
  seedInput.addEventListener("input", clearSeedError);

  const heightLabel = document.createElement("label");
  const worldHeightInput = document.createElement("input");
  worldHeightInput.className = "mc-save-world-height";
  worldHeightInput.type = "number";
  worldHeightInput.inputMode = "numeric";
  worldHeightInput.min = String(heightConfig.min);
  worldHeightInput.max = String(heightConfig.max);
  worldHeightInput.value = String(heightConfig.defaultHeight);
  worldHeightInput.setAttribute("aria-label", "Infinite world height");
  heightLabel.append("Height ", worldHeightInput);
  terrain.append(seedLabel, heightLabel);

  const gameModeSelect = document.createElement("select");
  gameModeSelect.className = "mc-save-game-mode";
  gameModeSelect.setAttribute("aria-label", "Starting game mode");
  const gameModes = getStartingGameModes();
  for (const mode of gameModes) {
    const option = document.createElement("option");
    option.value = mode;
    option.textContent = gameModeLabel(mode);
    gameModeSelect.append(option);
  }

  const resourceHint = document.createElement("p");
  resourceHint.className = "mc-save-meta mc-save-resource-hint";
  resourceHint.setAttribute("role", "status");

  const syncWorldControls = () => {
    const worldType = worldTypeSelect.value;
    const isDesign = worldType === "Design";
    terrain.hidden = !usesWorldSeed(worldType);
    if (terrain.hidden) clearSeedError();
    heightLabel.hidden = worldType !== "Infinite";
    gameModeSelect.hidden = isDesign;
    resourceHint.hidden = isDesign || gameModeSelect.value !== "survival";
    if (!resourceHint.hidden) resourceHint.textContent = survivalResourceHint(worldType);
  };
  worldTypeSelect.addEventListener("change", syncWorldControls);
  gameModeSelect.addEventListener("change", syncWorldControls);
  syncWorldControls();

  const create = createButton("New Save", "mc-save-new", () => {
    const worldType = isWorldTypeName(worldTypeSelect.value)
      ? worldTypeSelect.value
      : defaultWorldTypeName();
    if (worldType === "Design") {
      onCreate({ kind: "design" }, create);
      return;
    }
    let seed = null;
    if (usesWorldSeed(worldType) && seedInput.value !== "") {
      const bits = parseWorldSeed(seedInput.value);
      if (bits == null) {
        seedInput.setAttribute("aria-invalid", "true");
        seedError.textContent = "Seed: 0–4294967295 or leave blank for random.";
        seedInput.focus();
        return;
      }
      seed = unsignedSeed(bits);
    }
    const height = worldType === "Infinite"
      ? selectedInfiniteWorldHeight(worldHeightInput, heightConfig)
      : heightConfig.defaultHeight;
    onCreate({ kind: "new", worldType, height, gameMode: gameModeSelect.value, seed }, create);
  });
  controls.append(worldTypeSelect, gameModeSelect, create);
  toolbarRight.append(controls, terrain, seedError);
  return { toolbarRight, resourceHint };
}

function focusSave({ open, row }) {
  open.focus({ preventScroll: true });
  row.scrollIntoView({ block: "nearest" });
}

function navigateSaves(event, rows, index) {
  if (event.defaultPrevented || event.isComposing) return;
  if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;

  let target;
  switch (event.key) {
    case "ArrowUp": target = rows[index - 1]; break;
    case "ArrowDown": target = rows[index + 1]; break;
    case "Home": target = rows[0]; break;
    case "End": target = rows.at(-1); break;
    default: return;
  }
  event.preventDefault();
  if (target) focusSave(target);
}

function renderSaveList(list, slots, onOpen, onDelete) {
  list.replaceChildren();
  if (slots.length === 0) {
    const empty = document.createElement("p");
    empty.className = "mc-save-empty";
    empty.textContent = "No browser saves found.";
    list.append(empty);
  }
  const rows = slots.map((slot, index) =>
    createSaveRow(slot, () => onOpen(index), () => onDelete(slot, index))
  );
  for (const [index, { row, open }] of rows.entries()) {
    open.addEventListener("keydown", (event) => navigateSaves(event, rows, index));
    list.append(row);
  }
  return rows;
}

async function createSaveMenu({ onOpen }) {
  installStyles();
  const root = document.createElement("main");
  root.className = "mc-save-menu";

  const header = document.createElement("header");
  header.className = "mc-save-header";
  const title = document.createElement("h1");
  title.className = "mc-save-title";
  title.textContent = "Mooncraft";
  const subtitle = document.createElement("p");
  subtitle.className = "mc-save-subtitle";
  subtitle.textContent = "Select a local browser save, create a new world, or delete a save slot.";
  header.append(title, subtitle);

  const content = document.createElement("section");
  content.className = "mc-save-content";
  root.append(header, content);

  // Wait for the caller to mount the menu and for the action lock to release.
  let focusFrame = null;
  const restoreFocus = (focus) => {
    focusFrame = requestAnimationFrame(() => {
      focusFrame = null;
      if (root.isConnected && !root.inert && document.activeElement === document.body) {
        focus();
      }
    });
  };

  const message = document.createElement("p");
  message.setAttribute("role", "alert");
  const launch = async (opened, onFailure) => {
    root.remove();
    try {
      await onOpen(opened);
    } catch (error) {
      document.body.appendChild(root);
      onFailure();
      throw error;
    }
  };

  const runAction = async (action) => {
    if (!root.isConnected || root.inert) return;
    if (focusFrame !== null) cancelAnimationFrame(focusFrame);
    root.inert = true;
    message.remove();
    try {
      await action();
    } catch (error) {
      console.error("[save-menu] save action failed", error);
      message.textContent = error instanceof Error ? error.message : String(error);
      root.appendChild(message);
    } finally {
      root.inert = false;
    }
  };

  const deleteSlot = (selected, index) => {
    const ok = globalThis.confirm?.(`Delete "${selected.name}"?`) ?? true;
    if (!ok) return;
    void runAction(async () => {
      await deleteSaveSlot(selected.record);
      await render(index);
    });
  };

  const render = async (focusIndex = 0) => {
    content.replaceChildren();
    const slots = await listSaveSlots();

    const toolbar = document.createElement("div");
    toolbar.className = "mc-save-toolbar";
    const count = document.createElement("div");
    count.className = "mc-save-count";
    const list = document.createElement("div");
    list.className = "mc-save-list";
    const restoreRow = (row) => restoreFocus(() => focusSave(row));
    const openSlot = (index) => runAction(async () => {
      const opened = await openSaveSlot(slots[index].record);
      await launch(opened, () => {
        slots[index] = opened.slot;
        renderList(index);
      });
    });
    const renderList = (index) => {
      count.textContent = `${slots.length} save${slots.length === 1 ? "" : "s"}`;
      const rows = renderSaveList(list, slots, openSlot, deleteSlot);
      if (rows.length) restoreRow(rows[Math.min(index, rows.length - 1)]);
    };

    const { toolbarRight, resourceHint } = createWorldControls((world, create) => {
      void runAction(async () => {
        if (world.kind === "design") {
          await launch({ slot: world }, () => restoreFocus(() => create.focus()));
          return;
        }
        const slot = await createSaveSlot(`World ${slots.length + 1}`, world);
        await launch({ slot }, () => {
          // Creation already committed: retry Open, not New Save.
          slots.unshift(slot);
          renderList(0);
        });
      });
    });
    toolbar.append(count, toolbarRight);

    renderList(focusIndex);
    content.append(toolbar, resourceHint, list);
  };

  await render();
  return root;
}

export {
  createSaveMenu,
};
