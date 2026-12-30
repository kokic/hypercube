import { drawItemIcon, drawItemSlot, ICON_DEFAULT_CANVAS_SIZE, itemDisplayName, sameStack } from "./item-icons.js";

function itemCanvas() {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = ICON_DEFAULT_CANVAS_SIZE;
  return canvas;
}

const CRAFT_LABELS = {
  ready: "Craft",
  missing: "Missing",
  full: "No space",
  dead: "Respawn first",
};

function createRecipeRow({ product, material }, textures, onCraft) {
  const row = document.createElement("div");
  row.className = "recipe";
  const icon = itemCanvas();
  drawItemIcon(icon.getContext("2d"), textures, product);
  const output = document.createElement("span");
  output.textContent = `${itemDisplayName(product)} ×${product.count}`;
  const ingredient = document.createElement("span");
  ingredient.textContent = itemDisplayName(material);
  const amount = document.createElement("strong");
  ingredient.appendChild(amount);
  const action = document.createElement("button");
  action.type = "button";
  const craft = () => onCraft(product.name);
  row.append(icon, output, ingredient, action);
  return {
    row,
    sync({ available, status }) {
      amount.textContent = `${available} / ${material.count}`;
      action.textContent = CRAFT_LABELS[status];
      action.onclick = status === "ready" ? craft : null;
      action.setAttribute("aria-disabled", String(status !== "ready"));
      action.setAttribute("aria-label", `${action.textContent}: ${output.textContent}`);
    },
  };
}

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
  interactBarrel,
  getCraftRecipes,
  onCraft,
  onPickItem,
  onToggle,
  canToggle,
}) {
  const host = document.createElement("div");
  host.className = "mc-inventory";
  host.tabIndex = -1;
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
        --side-columns: 2;
        --size: min(52px,
          (100vw - 50px) / (var(--columns) + var(--side-columns)) - var(--gap),
          max(var(--min-size, 0px), (100vh - 80px - var(--hint-height)) / var(--rows) - var(--gap)));
      }
      .mc-inventory.survival {
        --side-columns: 0;
        --min-size: 18px;
        --hint-height: calc(3lh + 40px);
        align-items: safe center;
        overflow-y: auto;
      }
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
      .mc-inventory.survival .panel {
        width: min(100vw - 50px, var(--columns) * (52px + var(--gap)) - var(--gap));
      }
      .mc-inventory .slots {
        display: grid;
        justify-content: center;
        grid-template-columns: repeat(var(--columns), var(--size));
        grid-auto-rows: var(--size);
        gap: var(--gap);
      }
      .mc-inventory.survival:not(.crafting, .barrel) .slots {
        grid-template-rows: calc(var(--size) + 2 * var(--gap));
      }
      .mc-inventory.barrel {
        --hint-height: calc(5lh + 80px);
      }
      .mc-inventory.barrel .slots {
        grid-template-rows: var(--size) auto repeat(var(--barrel-rows), var(--size)) auto;
      }
      .mc-inventory .barrel-title, .mc-inventory .section-label { display: none; }
      .mc-inventory.barrel .barrel-title {
        display: block;
        font-size: 15px;
        line-height: 28px;
        margin: 0 34px 12px 0;
      }
      .mc-inventory.barrel .section-label {
        display: block;
        grid-column: 1 / -1;
        margin-top: var(--gap);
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
        color: inherit;
        font: inherit;
      }
      .mc-inventory .close {
        position: absolute;
        top: 18px;
        left: calc(100% + 2 * var(--gap));
        font-size: 16px;
      }
      .mc-inventory.survival .close {
        left: auto;
        right: 18px;
        width: 28px;
        height: 28px;
      }
      .mc-inventory .pages, .mc-inventory .recipes { display: none; }
      .mc-inventory.survival:not(.barrel) .pages {
        display: flex;
        gap: var(--gap);
        margin: 0 34px 12px 0;
      }
      .mc-inventory .pages button {
        flex: 1;
        height: 28px;
      }
      .mc-inventory .pages [aria-pressed=true] {
        background: #454545;
        border-color: #fff;
      }
      .mc-inventory.crafting .slot:not([data-key]) { display: none; }
      .mc-inventory.crafting .recipes {
        display: block;
        height: calc((var(--rows) - 1) * (var(--size) + var(--gap)) - var(--gap));
        margin-bottom: calc(3 * var(--gap));
        overflow-y: auto;
        overscroll-behavior: contain;
        scrollbar-width: thin;
      }
      .mc-inventory .recipe {
        display: grid;
        grid-template-columns: min(38px, var(--size)) 1.15fr 1fr 10ch;
        align-items: center;
        gap: var(--gap);
        padding: 4px;
        background: rgba(20, 20, 20, 0.8);
        overflow-wrap: anywhere;
      }
      .mc-inventory .recipe canvas { height: auto; }
      .mc-inventory .recipe + .recipe { margin-top: var(--gap); }
      .mc-inventory .recipe strong { display: block; }
      .mc-inventory .recipe button {
        width: 100%;
        height: auto;
        min-height: 30px;
        background: #454545;
        border-color: #aaa;
      }
      .mc-inventory .recipe [aria-disabled=true] {
        background: transparent;
        color: #ffcab5;
        border-color: transparent;
        cursor: default;
      }
      .mc-inventory button:not([aria-disabled=true]):hover,
      .mc-inventory button:focus-visible { outline: 2px solid #fff; }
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
      .mc-inventory .hints { display: none; }
      .mc-inventory.survival .hints {
        display: grid;
        place-items: center;
        margin-top: 12px;
        text-align: center;
      }
      .mc-inventory .hints span { grid-area: 1 / 1; }
      @media (max-height: 260px) {
        .mc-inventory.survival { --hint-height: 40px; }
        .mc-inventory.survival .hints { display: none; }
      }
      .mc-inventory.crafting .storage-hint,
      .mc-inventory:not(.crafting) .craft-hint { visibility: hidden; }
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
      <strong class="barrel-title"></strong>
      <div class="pages" role="group" aria-label="Inventory pages">
        <button type="button" class="storage">Inventory</button>
        <button type="button" class="craft">Crafting</button>
      </div>
      <div class="recipes"></div>
      <div class="slots">
        <strong class="section-label">Barrel</strong>
        <strong class="section-label">Inventory</strong>
      </div>
      <div class="hints">
        <span class="storage-hint">
          Select a hotbar slot. Left-click below to move or swap.<br>
          Matching stacks merge into storage. Shift+left-click: take one.<br>
          Right-click: store one. Empty hotbar slot? Take half (rounded up).
        </span>
        <span class="craft-hint">
          Materials: available / required. Each craft makes one batch.<br>
          Use ↑ and ↓ to browse, Enter to craft.
        </span>
      </div>
      <button type="button" class="close" aria-label="Close inventory">X</button>
    </div>
  `;
  const grid = host.querySelector(".slots");
  const barrelTitle = host.querySelector(".barrel-title");
  const [barrelLabel, inventoryLabel] = grid.querySelectorAll(".section-label");
  const nameLabel = host.querySelector(".name");
  const storageButton = host.querySelector(".storage");
  const craftButton = host.querySelector(".craft");
  const recipeList = host.querySelector(".recipes");
  const closeButton = host.querySelector(".close");
  closeButton.addEventListener("click", onToggle);
  parent.appendChild(host);

  // The cursor can inspect storage without changing the active hotbar slot.
  let cursor = 0;
  const slots = [];
  const itemCount = (snapshot) => snapshot.game_mode === "creative"
    ? creativeItems.length : snapshot.inventory_slots.length + (snapshot.barrel?.slots.length ?? 0);
  const itemAt = (snapshot, index) => {
    if (snapshot.game_mode === "creative") return creativeItems[index];
    const { inBarrel, sourceIndex } = slots[index];
    return (inBarrel ? snapshot.barrel.slots : snapshot.inventory_slots)[sourceIndex];
  };
  const columnsFor = (snapshot) => snapshot.game_mode === "creative" ? columns : hotbarSize;

  const moveCursor = (index) => {
    slots[cursor].cell.classList.remove("cursor");
    cursor = index;
    const { cell } = slots[cursor];
    cell.classList.add("cursor");
    nameLabel.textContent = itemDisplayName(itemAt(getInventorySnapshot(), cursor));
    nameLabel.style.left = `${cell.offsetLeft + cell.offsetWidth / 2}px`;
  };

  // Keep the buttons and scroll position stable as batches change the inventory.
  const recipes = [];
  const syncRecipes = () => {
    getCraftRecipes().forEach((recipe, index) => {
      if (!recipes[index]) {
        const view = createRecipeRow(recipe, textures, onCraft);
        recipes.push(view);
        recipeList.appendChild(view.row);
      }
      recipes[index].sync(recipe);
    });
  };

  let crafting = false;
  const canScrollInventory = () => host.classList.contains("survival") && host.scrollHeight > host.clientHeight;
  const navigateTo = (index) => {
    moveCursor(index);
    if (!crafting && canScrollInventory()) {
      slots[index].cell.scrollIntoView({ block: "nearest", inline: "nearest" });
    }
  };

  const showCrafting = (show) => {
    crafting = show;
    host.classList.toggle("crafting", show);
    storageButton.setAttribute("aria-pressed", String(!show));
    craftButton.setAttribute("aria-pressed", String(show));
    if (show) {
      syncRecipes();
      moveCursor(getInventorySnapshot().selected_hotbar_index);
    }
  };
  storageButton.addEventListener("click", () => {
    showCrafting(false);
    host.focus();
  });
  craftButton.addEventListener("click", () => showCrafting(true));
  // Keep native scrolling ahead of the window's hotbar handler, even at the ends.
  host.addEventListener("wheel", (event) => {
    if (canScrollInventory()) event.stopPropagation();
  }, { passive: true });
  recipeList.addEventListener("wheel", (event) => event.stopPropagation(), { passive: true });
  recipeList.addEventListener("scroll", () => {
    const focused = document.activeElement;
    if (!recipeList.contains(focused)) return;
    const button = focused.getBoundingClientRect();
    const list = recipeList.getBoundingClientRect();
    // Enter must not spend materials on a recipe scrolled out of view.
    if (button.bottom <= list.top || button.top >= list.bottom) {
      craftButton.focus({ preventScroll: true });
    }
  });

  const activate = (index, action) => {
    const snapshot = getInventorySnapshot();
    if (snapshot.game_mode === "survival" && index >= hotbarSize) {
      moveCursor(index);
      const { inBarrel, sourceIndex } = slots[index];
      const transfer = inBarrel ? interactBarrel : interactStorage;
      transfer(sourceIndex, action);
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
    const { barrel } = snapshot;
    host.classList.toggle("survival", snapshot.game_mode === "survival");
    host.classList.toggle("barrel", Boolean(barrel));
    closeButton.textContent = barrel ? "×" : "X";
    closeButton.setAttribute("aria-label", barrel ? "Close barrel" : "Close inventory");
    host.style.setProperty("--columns", width);
    host.style.setProperty("--rows", count / width);
    while (slots.length < count) {
      const index = slots.length;
      const cell = document.createElement("div");
      cell.className = "slot";
      if (index < hotbarSize) cell.dataset.key = String(index + 1);
      const canvas = itemCanvas();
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
      grid.appendChild(cell);
      slots.push({ cell, canvas });
    }
    const barrelSize = barrel?.slots.length ?? 0;
    const inventoryStart = hotbarSize + barrelSize;
    if (barrel) {
      barrelTitle.textContent = barrel.title;
      host.style.setProperty("--barrel-rows", barrelSize / width);
      slots[hotbarSize].cell.before(barrelLabel);
      slots[inventoryStart].cell.before(inventoryLabel);
    }
    slots.forEach((slot, index) => {
      slot.cell.hidden = index >= count;
      slot.cell.classList.remove("selected");
      // Player storage uses absolute inventory indices; barrel slots start at zero.
      slot.inBarrel = index >= hotbarSize && index < inventoryStart;
      if (slot.inBarrel) slot.sourceIndex = index - hotbarSize;
      else slot.sourceIndex = index < hotbarSize ? index : index - barrelSize;
    });
  };

  host.addEventListener("contextmenu", (event) => {
    if (getInventorySnapshot().game_mode === "survival") event.preventDefault();
  });

  const sync = (previous) => {
    const snapshot = getInventorySnapshot();
    if (!snapshot.inventory_open) {
      if (previous?.inventory_open) host.hidden = true;
      return;
    }
    const opening = !previous?.inventory_open || previous.game_mode !== snapshot.game_mode ||
      Boolean(previous.barrel) !== Boolean(snapshot.barrel);
    const creative = snapshot.game_mode === "creative";
    if (!opening && creative) return;
    const count = creative ? columns * rows : itemCount(snapshot);
    if (opening) {
      showCrafting(false);
      layout(snapshot, count);
      host.hidden = false;
      host.focus();
    }
    let stacksChanged = false;
    for (let i = 0; i < count; i += 1) {
      const item = itemAt(snapshot, i);
      if (!opening && sameStack(item, itemAt(previous, i))) continue;
      stacksChanged = true;
      drawItemSlot(slots[i].canvas, textures, item, { alpha: false });
    }
    if (crafting && stacksChanged) syncRecipes();
    const selected = snapshot.selected_hotbar_index;
    if (creative) {
      moveCursor(cursor < creativeItems.length ? cursor : 0);
    } else if (opening || previous.selected_hotbar_index !== selected) {
      if (!opening) slots[previous.selected_hotbar_index].cell.classList.remove("selected");
      slots[selected].cell.classList.add("selected");
      navigateTo(selected);
    } else if (!sameStack(itemAt(snapshot, cursor), itemAt(previous, cursor))) {
      nameLabel.textContent = itemDisplayName(itemAt(snapshot, cursor));
    }
  };

  const step = (dx, dy) => {
    const snapshot = getInventorySnapshot();
    const width = columnsFor(snapshot);
    const column = cursor % width + dx;
    if (column < 0 || column >= width) return;
    const next = cursor + dx + dy * width;
    if (next >= 0 && next < (crafting ? hotbarSize : itemCount(snapshot))) navigateTo(next);
  };

  const onKeyDown = (event) => {
    const { code, target } = event;
    const open = getInventorySnapshot().inventory_open;
    // Native buttons repeat Enter even when a modifier is held.
    if (event.repeat && event.key === "Enter" && host.contains(target)) {
      event.preventDefault();
      event.stopImmediatePropagation();
      return;
    }
    if (code !== "Escape") {
      if (event.isComposing || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
      if (!host.contains(target) &&
        (target.isContentEditable || target.matches("input, textarea, select, button"))) return;
    }
    if (code === "KeyE") {
      if (event.repeat || !canToggle()) return;
      onToggle();
    } else if (!open) {
      return;
    } else if (code === "Escape" || (code === "KeyX" && getInventorySnapshot().barrel)) {
      onToggle();
    } else if (crafting && code === "ArrowDown") {
      const row = target.closest(".recipe");
      const next = row ? row.nextElementSibling : recipeList.firstElementChild;
      next?.querySelector("button").focus();
    } else if (crafting && code === "ArrowUp") {
      const previous = target.closest(".recipe")?.previousElementSibling;
      (previous?.querySelector("button") ?? craftButton).focus();
    } else if (target === storageButton || target === craftButton) {
      if (code === "ArrowLeft" || code === "ArrowRight") {
        showCrafting(code === "ArrowRight");
        (crafting ? craftButton : storageButton).focus();
      } else if (code === "ArrowDown") {
        host.focus();
      } else return;
    } else if (target.matches("button")) {
      return;
    } else {
      switch (code) {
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
