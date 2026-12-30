import { drawItemSlot, ICON_DEFAULT_CANVAS_SIZE, itemDisplayName, sameStack } from "./item-icons.js";

function createInventoryUI({
  parent = document.body,
  textures,
  creativeItems,
  columns,
  rows,
  hotbarSize,
  getInventorySnapshot,
  onSelectHotbar,
  interactStorage,
  onPickItem,
  onToggle,
  canToggle,
}) {
  const host = document.createElement("div");
  host.className = "mc-inventory";
  host.hidden = true;
  host.innerHTML = `
    <style>
      .mc-inventory {
        position: fixed;
        inset: 0;
        z-index: 8;
        display: grid;
        place-items: center;
        background: rgba(0, 0, 0, 0.6);
        color: #fff;
        font: 12px monospace;
        user-select: none;
        --gap: 6px;
        --hint-height: 0px;
        --size: min(52px,
          (100vw - 50px) / (var(--columns) + 2) - var(--gap),
          (100vh - 80px - var(--hint-height)) / var(--rows) - var(--gap));
      }
      .mc-inventory.survival { --hint-height: 3lh; }
      .mc-inventory[hidden] { display: none; }
      .mc-inventory .panel {
        position: relative;
        width: min-content;
        padding: 18px;
        background: rgba(0, 0, 0, 0.35);
        border: 1px solid rgba(255, 255, 255, 0.08);
        border-radius: 4px;
        box-shadow: 0 12px 30px rgba(0, 0, 0, 0.45);
      }
      .mc-inventory .slots {
        display: grid;
        grid-template-columns: repeat(var(--columns), var(--size));
        grid-auto-rows: var(--size);
        gap: var(--gap);
      }
      .mc-inventory.survival .slots {
        grid-template-rows: calc(var(--size) + 2 * var(--gap));
      }
      .mc-inventory .slot, .mc-inventory button {
        position: relative;
        box-sizing: border-box;
        width: var(--size);
        height: var(--size);
        padding: 0;
        background: rgba(20, 20, 20, 0.8);
        border: 1px solid rgba(255, 255, 255, 0.08);
        box-shadow: inset 0 0 4px rgba(0, 0, 0, 0.7);
        cursor: pointer;
      }
      .mc-inventory button {
        position: absolute;
        top: 18px;
        left: calc(100% + 2 * var(--gap));
        color: inherit;
        font: 16px monospace;
      }
      .mc-inventory canvas {
        display: block;
        width: 100%;
        height: 100%;
        image-rendering: pixelated;
      }
      .mc-inventory.survival .slot[data-key]::after {
        content: attr(data-key);
        position: absolute;
        top: 0;
        left: 0;
        padding: 0 3px;
        background: rgba(0, 0, 0, 0.65);
      }
      .mc-inventory.survival .slot.selected::after {
        color: #111;
        background: #fff;
      }
      .mc-inventory .selected { outline: 2px solid #fff; }
      .mc-inventory .cursor, .mc-inventory .slot:hover {
        border-color: rgba(255, 255, 255, 0.7);
        box-shadow: 0 0 0 2px rgba(255, 255, 255, 0.25);
      }
      .mc-inventory .hint {
        display: none;
        margin-top: 12px;
        text-align: center;
      }
      .mc-inventory.survival .hint { display: block; }
      .mc-inventory .name {
        position: absolute;
        bottom: calc(100% + 6px);
        transform: translateX(-50%);
        padding: 2px 6px;
        background: rgba(0, 0, 0, 0.45);
        border-radius: 3px;
        text-shadow: 0 2px 4px rgba(0, 0, 0, 0.7);
        white-space: nowrap;
        pointer-events: none;
      }
      .mc-inventory .name:empty { display: none; }
    </style>
    <div class="panel">
      <div class="name"></div>
      <div class="slots"></div>
      <div class="hint">
        Select a hotbar slot. Left-click below to move or swap.<br>
        Matching stacks merge into storage. Shift+left-click: take one.<br>
        Right-click: store one. Empty hotbar slot? Take half (rounded up).
      </div>
      <button type="button" aria-label="Close inventory">X</button>
    </div>
  `;
  const grid = host.querySelector(".slots");
  const nameLabel = host.querySelector(".name");
  const closeButton = host.querySelector("button");
  closeButton.addEventListener("click", onToggle);
  parent.appendChild(host);

  // The cursor can inspect storage without changing the active hotbar slot.
  let cursor = 0;
  const slots = [];
  const itemsFor = (snapshot) => snapshot.game_mode === "creative"
    ? creativeItems : snapshot.inventory_slots;
  const columnsFor = (snapshot) => snapshot.game_mode === "creative" ? columns : hotbarSize;

  const moveCursor = (index) => {
    slots[cursor].cell.classList.remove("cursor");
    cursor = index;
    const { cell } = slots[cursor];
    cell.classList.add("cursor");
    nameLabel.textContent = itemDisplayName(itemsFor(getInventorySnapshot())[cursor]);
    nameLabel.style.left = `${cell.offsetLeft + cell.offsetWidth / 2}px`;
  };

  const activate = (index, action) => {
    const snapshot = getInventorySnapshot();
    if (snapshot.game_mode === "survival" && index >= hotbarSize) {
      moveCursor(index);
      interactStorage(index, action);
      return;
    }
    if (action === "secondary") return;
    if (snapshot.game_mode === "creative") {
      const item = creativeItems[index];
      if (!item) return;
      moveCursor(index);
      onPickItem(item);
    } else if (snapshot.game_mode === "survival") {
      moveCursor(index);
      onSelectHotbar(index);
    }
  };

  const layout = (snapshot, count) => {
    const width = columnsFor(snapshot);
    host.classList.toggle("survival", snapshot.game_mode === "survival");
    host.style.setProperty("--columns", width);
    host.style.setProperty("--rows", count / width);
    while (slots.length < count) {
      const index = slots.length;
      const cell = document.createElement("div");
      cell.className = "slot";
      if (index < hotbarSize) cell.dataset.key = String(index + 1);
      const canvas = document.createElement("canvas");
      canvas.width = canvas.height = ICON_DEFAULT_CANVAS_SIZE;
      cell.appendChild(canvas);
      cell.addEventListener("click", (event) => {
        if (event.button !== 0) return;
        event.stopPropagation();
        activate(index, event.shiftKey ? "take-one" : "primary");
      });
      cell.addEventListener("auxclick", (event) => {
        if (event.button !== 2 || event.shiftKey) return;
        event.preventDefault();
        event.stopPropagation();
        activate(index, "secondary");
      });
      cell.addEventListener("contextmenu", (event) => {
        if (index < hotbarSize || getInventorySnapshot().game_mode !== "survival") return;
        event.preventDefault();
        event.stopPropagation();
      });
      grid.appendChild(cell);
      slots.push({ cell, canvas });
    }
    slots.forEach(({ cell }, index) => {
      cell.hidden = index >= count;
      cell.classList.remove("selected");
    });
  };

  const sync = (previous) => {
    const snapshot = getInventorySnapshot();
    if (!snapshot.inventory_open) {
      if (previous?.inventory_open) host.hidden = true;
      return;
    }
    const opening = !previous?.inventory_open || previous.game_mode !== snapshot.game_mode;
    const creative = snapshot.game_mode === "creative";
    if (!opening && creative) return;
    const items = itemsFor(snapshot);
    const count = creative ? columns * rows : items.length;
    if (opening) {
      layout(snapshot, count);
      host.hidden = false;
    }
    for (let i = 0; i < count; i += 1) {
      if (!opening && sameStack(items[i], previous.inventory_slots[i])) continue;
      drawItemSlot(slots[i].canvas, textures, items[i], { alpha: false });
    }
    const selected = snapshot.selected_hotbar_index;
    if (creative) {
      moveCursor(cursor < items.length ? cursor : 0);
    } else if (opening || previous.selected_hotbar_index !== selected) {
      if (!opening) slots[previous.selected_hotbar_index].cell.classList.remove("selected");
      slots[selected].cell.classList.add("selected");
      moveCursor(selected);
    } else if (!sameStack(items[cursor], previous.inventory_slots[cursor])) {
      nameLabel.textContent = itemDisplayName(items[cursor]);
    }
  };

  const step = (dx, dy) => {
    const snapshot = getInventorySnapshot();
    const width = columnsFor(snapshot);
    const column = cursor % width + dx;
    if (column < 0 || column >= width) return;
    const next = cursor + dx + dy * width;
    if (next >= 0 && next < itemsFor(snapshot).length) moveCursor(next);
  };

  const onKeyDown = (event) => {
    const open = getInventorySnapshot().inventory_open;
    if (event.code !== "Escape") {
      if (event.isComposing || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
      const target = event.target;
      if (target?.isContentEditable || target?.matches?.("input, textarea, select, button")) return;
    }
    if (event.code === "KeyE") {
      if (event.repeat || !canToggle()) return;
      onToggle();
    } else {
      if (!open) return;
      switch (event.code) {
        case "Escape": onToggle(); break;
        case "ArrowLeft": step(-1, 0); break;
        case "ArrowRight": step(1, 0); break;
        case "ArrowUp": step(0, -1); break;
        case "ArrowDown": step(0, 1); break;
        case "Enter":
        case "NumpadEnter":
          if (!event.repeat) activate(cursor, "primary");
          break;
        default: return;
      }
    }
    event.preventDefault();
    event.stopImmediatePropagation();
  };
  window.addEventListener("keydown", onKeyDown, { capture: true });

  return {
    sync,
    dispose: () => {
      window.removeEventListener("keydown", onKeyDown, { capture: true });
      host.remove();
    },
  };
}

export { createInventoryUI };
