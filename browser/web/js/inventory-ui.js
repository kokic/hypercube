import { drawItemIcon, drawItemSlot, ICON_DEFAULT_CANVAS_SIZE, itemDisplayName, sameSlotImage, sameStack } from "./item-icons.js";

function itemCanvas() {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = ICON_DEFAULT_CANVAS_SIZE;
  return canvas;
}

function searchText(item) {
  return `${itemDisplayName(item)}\n${item.name}`.toLowerCase();
}

function inView(element, ...viewports) {
  let { top, bottom } = element.getBoundingClientRect();
  for (const viewport of viewports) {
    const bounds = viewport.getBoundingClientRect();
    top = Math.max(top, bounds.top);
    bottom = Math.min(bottom, bounds.bottom);
  }
  return top < bottom;
}

const CRAFT_LABELS = {
  ready: "Craft",
  max_only: "Use Shift",
  missing: "Missing",
  full: "No space",
  dead: "Respawn first",
};

function createRecipeRow({ product, materials }, textures, onCraft) {
  const row = document.createElement("div");
  row.className = "recipe";
  const icon = itemCanvas();
  drawItemIcon(icon.getContext("2d"), textures, product);
  const output = document.createElement("span");
  output.textContent = `${itemDisplayName(product)} ×${product.count}`;
  const ingredients = document.createElement("div");
  ingredients.className = "materials";
  const lines = materials.map((material) => {
    const line = document.createElement("div");
    const name = itemDisplayName(material);
    const amount = document.createElement("strong");
    line.append(name, amount);
    ingredients.appendChild(line);
    return { line, name, amount };
  });
  const action = document.createElement("button");
  action.type = "button";
  row.append(icon, output, ingredients, action);
  return {
    row,
    action,
    search: searchText(product),
    sync({ materials, status, max_output }) {
      const details = materials.map(({ available, required, missing }, index) => {
        const { line, name, amount } = lines[index];
        line.classList.toggle("missing", missing);
        amount.textContent = `${available} / ${required}`;
        return `${name}: ${available} available, ${required} required${missing ? ", missing" : ""}`;
      });
      const enabled = max_output !== undefined;
      const label = CRAFT_LABELS[status];
      const shortcut = enabled ? ` Shift+Enter: make ${max_output}.` : "";
      action.textContent = enabled ? `${label}\nMax: ${max_output}` : label;
      action.setAttribute("aria-disabled", String(!enabled));
      action.setAttribute("aria-label", `${label}: ${output.textContent}.${shortcut} ${details.join("; ")}`);
      const craft = (event) => {
        if (event.isComposing || event.altKey || event.ctrlKey || event.metaKey) return;
        if (status === "ready" || event.shiftKey) onCraft(action, product.name, event.shiftKey);
      };
      action.onclick = enabled ? craft : null;
      action.onkeydown = (event) => {
        if (event.key !== "Enter") return;
        // Native keyboard clicks do not reliably carry Shift.
        event.preventDefault();
        if (enabled) craft(event);
      };
    },
  };
}

function drawWaymarks(canvas, waymarks, width, position) {
  canvas.style.display = waymarks.length ? "" : "none";
  if (!waymarks.length) return;
  // Keep each two-pixel glyph texel at least one CSS pixel on small maps.
  const span = Math.min(width, 2 * canvas.parentElement.clientWidth);
  // Pad the overlay, not the projection, so symbols on the rim stay whole.
  const padding = Math.max(...waymarks.map(({ glyph }) => glyph.length + 2));
  canvas.width = canvas.height = span + 2 * padding;
  canvas.style.width = canvas.style.height = `${canvas.width / span * 100}%`;
  const ctx = canvas.getContext("2d");
  const center = (index) => Math.round(canvas.width / 2 + position(index) * span / width);
  for (const { glyph, color, cells } of waymarks) {
    const path = new Path2D();
    const n = glyph.length;
    for (let row = 0; row < n; row += 1) {
      for (let col = 0; col < n; col += 1) {
        if (glyph[row] & (1 << (n - 1 - col))) path.rect(2 * col - n, 2 * row - n, 2, 2);
      }
    }
    for (const { x, y } of cells) {
      ctx.setTransform(1, 0, 0, 1, center(x), center(y));
      ctx.fillStyle = "#24212a";
      ctx.fillRect(-n - 2, -n - 2, 2 * n + 4, 2 * n + 4);
      ctx.fillStyle = color;
      ctx.fill(path);
    }
  }
}

function drawFieldMap(panel, { size, rgba, heading, camp, waymarks }) {
  const canvas = panel.querySelector(".terrain");
  canvas.width = canvas.height = size;
  const pixels = new Uint8ClampedArray(rgba.buffer, rgba.byteOffset, rgba.byteLength);
  canvas.getContext("2d").putImageData(new ImageData(pixels, size), 0, 0);

  const overlay = panel.querySelector("svg");
  overlay.querySelector(".player").setAttribute("transform", `rotate(${heading * 180 / Math.PI})`);
  const width = overlay.viewBox.baseVal.width;
  const position = (index) => ((index + 0.5) / size - 0.5) * width;
  drawWaymarks(panel.querySelector(".waymarks"), waymarks, width, position);
  const marker = overlay.querySelector(".camp");
  marker.style.display = camp ? "" : "none";
  if (!camp) return;
  const y = position(camp.y);
  marker.setAttribute("transform", `translate(${position(camp.x)} ${y})`);
  // Keep the pin on the exact cell, but point the tent away from the player and edges.
  const outward = y < 0 ? -26 : 26;
  const offset = Math.abs(y) + 40 > width / 2 ? -outward : outward;
  marker.querySelector("line").setAttribute("y2", offset);
  marker.querySelector("path").setAttribute("transform", `translate(0 ${offset})`);
}

function createInventoryUI({
  parent = document.body,
  designer,
  textures,
  creativeItems,
  columns,
  hotbarSize,
  getInventorySnapshot,
  onSelectHotbar,
  interactStorage,
  swapStorage,
  setBeltLantern,
  interactContainer,
  transferBarrelStack,
  getCraftRecipes,
  onCraft,
  onPickItem,
  onOpenFieldMap,
  onToggle,
  canUseItems,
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
        align-items: safe center;
        justify-items: center;
        overflow-y: auto;
        background: rgba(0, 0, 0, 0.6);
        color: #fff;
        font: 12px monospace;
        user-select: none;
        --gap: 6px;
        --hint-height: 0px;
        --side-columns: 2;
        --size: min(52px,
          (100vw - 50px) / (var(--columns) + var(--side-columns)) - var(--gap),
          max(18px, (100vh - 80px - var(--hint-height) - var(--belt-height, 0px) - var(--search-height, 0px)) / var(--rows) - var(--gap)));
      }
      .mc-inventory.tabbed, .mc-inventory.container {
        --side-columns: 0;
        --hint-height: 40px;
      }
      .mc-inventory:not(.catalog) { --hint-height: calc(3lh + 40px); }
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
      .mc-inventory:not(.catalog) .panel {
        width: min(100vw - 50px, var(--columns) * (52px + var(--gap)) - var(--gap));
      }
      .mc-inventory .panel.field-map {
        width: min(512px, 100vw - 50px, max(160px, 100vh - 90px));
      }
      .mc-inventory .map-title { display: flex; justify-content: space-between; }
      .mc-inventory .map-sheet {
        position: relative;
        aspect-ratio: 1;
        background: #e6d9ba;
      }
      .mc-inventory .map-sheet .waymarks {
        position: absolute;
        top: 50%;
        left: 50%;
        transform: translate(-50%, -50%);
      }
      .mc-inventory .map-sheet svg {
        position: absolute;
        inset: 0;
        width: 100%;
        height: 100%;
        overflow: visible;
      }
      .mc-inventory .slots {
        display: grid;
        justify-content: center;
        grid-template-columns: repeat(var(--columns), var(--size));
        gap: var(--gap);
      }
      .mc-inventory:not(.catalog, .crafting, .container) .slots {
        grid-template-rows: calc(var(--size) + 2 * var(--gap));
      }
      .mc-inventory.container {
        --hint-height: calc(5lh + 80px);
      }
      .mc-inventory .container-title { display: none; }
      .mc-inventory.container .container-title { display: block; }
      .mc-inventory .container-title, .mc-inventory .map-title {
        font-size: 15px;
        line-height: 28px;
        margin: 0 34px 12px 0;
      }
      .mc-inventory .section-label, .mc-inventory .furnace {
        grid-column: 1 / -1;
        margin-top: var(--gap);
      }
      .mc-inventory .furnace {
        display: grid;
        grid-template-columns: 2fr 2fr 3fr 2fr;
        align-items: end;
        row-gap: var(--gap);
        text-align: center;
      }
      .mc-inventory .furnace strong { grid-column: 1 / -1; }
      .mc-inventory .furnace .slot { margin: var(--gap) auto 0; }
      .mc-inventory .smelting { min-width: 0; }
      .mc-inventory .smelting div {
        display: flex;
        align-items: center;
        height: var(--size);
        margin-top: var(--gap);
        font-size: 20px;
      }
      .mc-inventory .smelting progress {
        width: 100%;
        min-width: 0;
        height: 12px;
        accent-color: #ffb456;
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
      .mc-inventory:is(.tabbed, .container) .close, .mc-inventory .field-map .close {
        left: auto;
        right: 18px;
        width: 28px;
        height: 28px;
      }
      .mc-inventory .pages, .mc-inventory .recipes { display: none; }
      .mc-inventory.tabbed .pages {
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
      .mc-inventory:is(.catalog, .crafting) { --search-height: 40px; }
      .mc-inventory .search:not([hidden]) {
        display: flex;
        gap: var(--gap);
        height: 28px;
        margin-bottom: 12px;
      }
      .mc-inventory .search input {
        flex: 1;
        min-width: 0;
        width: 0;
        padding: 0 8px;
        background: rgba(20, 20, 20, 0.8);
        color: inherit;
        font: inherit;
        border: 1px solid #aaa;
        user-select: text;
      }
      .mc-inventory .search input::placeholder { color: #ccc; }
      .mc-inventory .search button { width: 28px; height: 28px; font-size: 16px; }
      .mc-inventory .search button:disabled { visibility: hidden; }
      .mc-inventory .no-results { grid-column: 1 / -1; text-align: center; padding: 12px; }
      .mc-inventory.catalog .slots {
        align-content: start;
        min-height: min(calc(var(--rows) * (var(--size) + var(--gap)) - var(--gap)),
          max(0px, 100vh - 40px - var(--hint-height) - var(--search-height)));
      }
      .mc-inventory.crafting .slot:not([data-key]) { display: none; }
      .mc-inventory.crafting .recipes {
        display: block;
        height: max(128px, (var(--rows) - 1) * (var(--size) + var(--gap)) - var(--gap));
        margin-bottom: calc(3 * var(--gap));
        overflow-y: auto;
        overscroll-behavior: contain;
        scrollbar-width: thin;
      }
      .mc-inventory:has(.belt-lantern:not([hidden])) { --belt-height: 58px; }
      .mc-inventory .belt-lantern:not([hidden]) {
        grid-template-columns: 38px 1fr 10ch;
        margin-top: 12px;
      }
      .mc-inventory .belt-lantern canvas { background: rgba(0, 0, 0, 0.7); }
      .mc-inventory .belt-lantern .reason { display: block; color: #ffcab5; }
      .mc-inventory .recipe { grid-template-columns: min(38px, var(--size)) 1fr 1.2fr 10ch; }
      .mc-inventory .recipe:not([hidden]), .mc-inventory .belt-lantern:not([hidden]) {
        display: grid;
        align-items: center;
        gap: var(--gap);
        padding: 4px;
        background: rgba(20, 20, 20, 0.8);
        overflow-wrap: anywhere;
      }
      .mc-inventory :is(.recipe, .belt-lantern) canvas { height: auto; }
      .mc-inventory .recipe:not([hidden]) ~ .recipe { margin-top: var(--gap); }
      .mc-inventory .recipe .materials { display: grid; gap: var(--gap); }
      .mc-inventory .recipe .materials > div {
        display: flex;
        flex-wrap: wrap;
        justify-content: space-between;
        column-gap: var(--gap);
      }
      .mc-inventory .recipe .missing { color: #ffcab5; }
      .mc-inventory :is(.recipe, .belt-lantern) button {
        width: 100%;
        height: auto;
        min-height: 30px;
        white-space: pre-line;
        background: #454545;
        border-color: #aaa;
      }
      .mc-inventory :is(.recipe, .belt-lantern) [aria-disabled=true] {
        background: transparent;
        color: #ffcab5;
        border-color: transparent;
        cursor: default;
      }
      .mc-inventory button:not([aria-disabled=true]):hover,
      .mc-inventory button:focus-visible,
      .mc-inventory .search input:focus { outline: 2px solid #fff; }
      .mc-inventory canvas {
        display: block;
        width: 100%;
        height: 100%;
        image-rendering: pixelated;
      }
      .mc-inventory:not(.catalog) .slot[data-key]::after {
        content: attr(data-key);
        position: absolute;
        top: 0;
        left: 0;
        padding: 0 3px;
        background: rgba(0, 0, 0, 0.65);
      }
      .mc-inventory:not(.catalog) .slot.selected::after {
        color: #111;
        background: #fff;
      }
      .mc-inventory .selected { outline: 2px solid #fff; }
      .mc-inventory .cursor, .mc-inventory .slot:hover {
        border-color: rgba(255, 255, 255, 0.7);
        box-shadow: 0 0 0 2px rgba(255, 255, 255, 0.25);
      }
      .mc-inventory .hints { display: none; }
      .mc-inventory:not(.catalog) .hints {
        display: grid;
        place-items: center;
        margin-top: 12px;
        text-align: center;
      }
      .mc-inventory .hints span { grid-area: 1 / 1; }
      @media (max-height: 260px) {
        .mc-inventory:not(.catalog) { --hint-height: 40px; }
        .mc-inventory:not(.catalog) .hints { display: none; }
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
      .mc-inventory .notice {
        position: fixed;
        top: 0;
        left: 50%;
        transform: translateX(-50%);
        padding: 2px 6px;
        white-space: nowrap;
        background: rgba(0, 0, 0, 0.9);
        pointer-events: none;
      }
      .mc-inventory .name:empty, .mc-inventory .notice:empty { display: none; }
    </style>
    <div class="panel">
      <div class="name"></div>
      <strong class="container-title"></strong>
      <div class="pages" role="group" aria-label="Inventory pages">
        <button type="button"></button>
        <button type="button"></button>
      </div>
      <div class="search" hidden>
        <input type="text" role="searchbox" autocomplete="off" spellcheck="false">
        <button type="button" aria-label="Clear search">×</button>
      </div>
      <div class="recipes"></div>
      <div class="slots">
        <strong class="section-label">Barrel</strong>
        <div class="furnace">
          <strong></strong>
          <div class="furnace-cell">Input</div>
          <div class="furnace-cell">Fuel</div>
          <div class="smelting">
            Burn left: <span></span>
            <div><progress aria-label="Smelting progress" value="0"></progress>→</div>
          </div>
          <div class="furnace-cell" title="Select an empty slot or a matching stack. Right-click to take half.">Take only</div>
        </div>
        <strong class="section-label">Inventory</strong>
      </div>
      <div class="belt-lantern" hidden>
        <div role="status">Belt lantern · <strong></strong><span class="reason"></span></div>
        <button type="button"></button>
      </div>
      <div class="hints">
        <span class="storage-hint">
          <span class="storage-controls"></span><br>
          Matching stacks merge into storage. Shift+left-click: take one.<br>
          Right-click: store one. Empty hotbar slot? Take half (rounded up).
        </span>
        <span class="craft-hint">
          Materials: available / required per batch. ↑ ↓ to browse.<br>
          Click or Enter: one batch.<br>
          Shift+click or Shift+Enter: Max (total items that fit).
        </span>
      </div>
      <button type="button" class="close" aria-label="Close inventory">X</button>
    </div>
    <div class="panel field-map" hidden>
      <strong class="map-title">Field Map<span aria-label="North up">N ↑</span></strong>
      <div class="map-sheet">
        <canvas class="terrain" aria-label="Nearby terrain"></canvas>
        <canvas class="waymarks" aria-label="Exposed waymarks"></canvas>
        <svg viewBox="-256 -256 512 512" stroke="#24212a" stroke-width="3" stroke-linejoin="round">
          <g class="camp" fill="#ffbc4c">
            <title>Camp</title>
            <line/>
            <circle r="4"/>
            <path d="M-11 8 0 -10 11 8H4L0 0 -4 8Z"/>
          </g>
          <path class="player" fill="white" d="M0 -14 10 10 0 6 -10 10Z"><title>You</title></path>
        </svg>
      </div>
      <button type="button" class="close" aria-label="Close Field Map">×</button>
    </div>
    <div class="notice" role="status"></div>
  `;
  const panel = host.querySelector(".panel");
  const mapPanel = host.querySelector(".field-map");
  const grid = host.querySelector(".slots");
  const containerTitle = host.querySelector(".container-title");
  const [barrelLabel, inventoryLabel] = grid.querySelectorAll(".section-label");
  const furnacePanel = grid.querySelector(".furnace");
  const furnaceLabel = furnacePanel.querySelector("strong");
  const furnaceCells = furnacePanel.querySelectorAll(".furnace-cell");
  const progress = furnacePanel.querySelector("progress");
  const burnTime = furnacePanel.querySelector(".smelting span");
  const nameLabel = host.querySelector(".name");
  const [firstButton, secondButton] = host.querySelectorAll(".pages button");
  const storageControls = host.querySelector(".storage-controls");
  const notice = host.querySelector(".notice");
  let noticeTimer;
  const clearNotice = () => {
    clearTimeout(noticeTimer);
    notice.textContent = "";
  };
  const searchBar = panel.querySelector(".search");
  const search = searchBar.querySelector("input");
  const clearSearch = searchBar.querySelector("button");
  const noResults = document.createElement("div");
  noResults.className = "no-results";
  noResults.setAttribute("role", "status");
  const recipeList = host.querySelector(".recipes");
  const belt = panel.querySelector(".belt-lantern");
  const beltIcon = itemCanvas();
  belt.prepend(beltIcon);
  const beltStatus = belt.querySelector("strong");
  const beltReason = belt.querySelector(".reason");
  const beltAction = belt.querySelector("button");
  const closeButton = panel.querySelector(".close");
  const mapClose = mapPanel.querySelector(".close");
  closeButton.addEventListener("click", onToggle);
  mapClose.addEventListener("click", onToggle);
  parent.appendChild(host);

  // The cursor can inspect storage without changing the active hotbar slot.
  let page;
  let cursor = 0;
  let catalogCursor = 0;
  // Reusing a cell on a different page must not turn a stationary pointer into a swap.
  let cursorInput;
  const releaseCursor = () => { cursorInput = undefined; };
  const usePointer = () => { cursorInput = "pointer"; };
  host.addEventListener("pointermove", usePointer);
  host.addEventListener("pointerdown", usePointer);
  host.addEventListener("blur", releaseCursor);
  const slots = [];
  const creativeSlotCount = Math.ceil(creativeItems.length / columns) * columns;
  const catalogSearch = creativeItems.map(searchText);
  let catalogResults = [];
  let recipeResults = [];
  const storageSize = (snapshot) => snapshot.inventory_slots.length + (snapshot.container?.slots.length ?? 0);
  const itemAt = (snapshot, index) => {
    if (page === "catalog") return creativeItems[index];
    const { inContainer, sourceIndex } = slots[index];
    return (inContainer ? snapshot.container.slots : snapshot.inventory_slots)[sourceIndex];
  };
  const gridWidth = () => page === "catalog" ? columns : hotbarSize;
  const inBackpack = (snapshot) => page === "storage" && !snapshot.container && !designer;
  const inBarrel = (snapshot) => page === "storage" && snapshot.container && !snapshot.container.furnace;

  beltAction.addEventListener("keydown", (event) => {
    if ((event.key === "Enter" || event.code === "Space") &&
      (event.repeat || event.isComposing || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey)) {
      event.preventDefault();
    }
  });
  beltAction.addEventListener("click", (event) => {
    const snapshot = getInventorySnapshot();
    if (!snapshot.inventory_open || !inBackpack(snapshot) || !canUseItems()) return;
    if (event.detail) host.focus({ preventScroll: true });
    if (!snapshot.can_move_belt_lantern || event.detail > 1 ||
      event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
    setBeltLantern(!snapshot.belt_lantern);
  });

  const syncBelt = (snapshot, previous) => {
    if (belt.hidden) return;
    const { belt_lantern: lantern, can_move_belt_lantern: enabled } = snapshot;
    if (!previous || !sameSlotImage(previous.belt_lantern, lantern)) {
      drawItemSlot(beltIcon, textures, lantern);
      beltStatus.textContent = lantern ? "Equipped" : "Empty";
      beltAction.textContent = lantern ? "Unequip" : "Equip";
      beltAction.setAttribute("aria-label", `${beltAction.textContent} belt lantern`);
    } else if (previous.can_move_belt_lantern === enabled) return;
    beltAction.setAttribute("aria-disabled", String(!enabled));
    beltReason.textContent = enabled ? "" : lantern ? "Inventory full" : "Select a lantern in the hotbar.";
  };

  const moveCursor = (index) => {
    slots[cursor].cell.classList.remove("cursor");
    cursor = index;
    if (page === "catalog") catalogCursor = index;
    const { cell } = slots[cursor];
    cell.classList.add("cursor");
    nameLabel.textContent = itemDisplayName(itemAt(getInventorySnapshot(), cursor));
    nameLabel.style.left = `${cell.offsetLeft + cell.offsetWidth / 2}px`;
  };

  // Keep the buttons and scroll position stable as batches change the inventory.
  const recipes = [];
  const craftVisible = (action, name, maximum) => {
    if (page === "crafting" && canUseItems() && inView(action, recipeList, host)) onCraft(name, maximum);
  };
  const syncRecipes = () => {
    getCraftRecipes().forEach((recipe, index) => {
      if (!recipes[index]) {
        const view = createRecipeRow(recipe, textures, craftVisible);
        recipes.push(view);
        recipeList.appendChild(view.row);
      }
      recipes[index].sync(recipe);
    });
  };

  const canScrollInventory = () => host.scrollHeight > host.clientHeight;
  const navigateTo = (index, byArrow = false) => {
    if (byArrow) cursorInput = "keyboard";
    else if (cursorInput === "keyboard") releaseCursor();
    moveCursor(index);
    if (page !== "crafting" && canScrollInventory()) {
      slots[index].cell.scrollIntoView({ block: "nearest", inline: "nearest" });
    }
  };

  const filterResults = (opening = false) => {
    if (page !== "catalog" && page !== "crafting") return;
    const query = search.value.trim().toLowerCase();
    clearSearch.disabled = !search.value;
    releaseCursor();
    if (!opening) host.scrollTop = 0;
    if (page === "crafting") {
      recipeResults = recipes.filter((view) => {
        const match = view.search.includes(query);
        view.row.hidden = !match;
        return match;
      });
      noResults.hidden = recipeResults.length !== 0;
      recipeList.scrollTop = 0;
    } else {
      // Compact the grid, not the slot identities captured by the click handlers.
      catalogResults = [];
      for (let index = 0; index < creativeSlotCount; index += 1) {
        const match = catalogSearch[index]?.includes(query);
        slots[index].cell.hidden = query !== "" && !match;
        if (match) catalogResults.push(index);
      }
      noResults.hidden = catalogResults.length !== 0;
      if (catalogResults.length) {
        if (opening) navigateTo(catalogCursor);
        else moveCursor(catalogResults[0]);
      } else {
        slots[cursor].cell.classList.remove("cursor");
        nameLabel.textContent = "";
      }
    }
  };
  search.addEventListener("focus", releaseCursor);
  search.addEventListener("input", () => filterResults());
  clearSearch.addEventListener("click", () => {
    search.value = "";
    search.focus({ preventScroll: true });
    filterResults();
  });

  const showPage = (second, keepTabFocus = false) => {
    const snapshot = getInventorySnapshot();
    const creative = snapshot.game_mode === "creative";
    page = creative ? (second ? "storage" : "catalog") : (second ? "crafting" : "storage");
    releaseCursor();
    clearNotice();
    host.classList.toggle("tabbed", !snapshot.container && !(creative && designer));
    host.classList.toggle("catalog", page === "catalog");
    host.classList.toggle("crafting", page === "crafting");
    firstButton.textContent = creative ? "Catalog" : "Inventory";
    secondButton.textContent = creative ? "Storage" : "Crafting";
    firstButton.setAttribute("aria-pressed", String(!second));
    secondButton.setAttribute("aria-pressed", String(second));
    search.value = "";
    searchBar.hidden = page === "storage";
    render(snapshot);
    if (!searchBar.hidden) {
      const catalog = page === "catalog";
      const label = catalog ? "Search items" : "Search recipes";
      search.setAttribute("aria-label", label);
      search.placeholder = `${label}…`;
      noResults.textContent = catalog ? "No matching items" : "No matching recipes";
      (catalog ? grid : recipeList).appendChild(noResults);
      filterResults(true);
    }
    if (keepTabFocus || page === "crafting") (second ? secondButton : firstButton).focus();
    else host.focus({ preventScroll: true });
  };
  firstButton.addEventListener("click", () => showPage(false));
  secondButton.addEventListener("click", () => showPage(true));
  // Keep native scrolling ahead of the window's hotbar handler, even at the ends.
  host.addEventListener("wheel", (event) => {
    if (!canScrollInventory() && !searchBar.contains(event.target)) return;
    releaseCursor();
    event.stopPropagation();
  }, { passive: true });
  recipeList.addEventListener("wheel", (event) => event.stopPropagation(), { passive: true });
  // Enter must not activate a recipe or equipment action scrolled out of view.
  const releaseHiddenAction = () => {
    const focused = document.activeElement;
    if (recipeList.contains(focused) && !inView(focused, recipeList, host)) {
      secondButton.focus({ preventScroll: true });
    } else if (focused === beltAction && !inView(beltAction, host)) {
      const tab = getInventorySnapshot().game_mode === "creative" ? secondButton : firstButton;
      tab.focus({ preventScroll: true });
    }
  };
  recipeList.addEventListener("scroll", releaseHiddenAction);
  host.addEventListener("scroll", releaseHiddenAction);

  const activate = (index, action) => {
    const snapshot = getInventorySnapshot();
    if (!snapshot.inventory_open || !canUseItems()) return;
    if (page === "storage" && (index >= hotbarSize || action === "transfer")) {
      moveCursor(index);
      const { inContainer, sourceIndex } = slots[index];
      if (action === "transfer") {
        transferBarrelStack(inContainer ? "barrel" : "player", sourceIndex);
      } else {
        const transfer = inContainer ? interactContainer : interactStorage;
        transfer(sourceIndex, action);
      }
      return;
    }
    if (action === "secondary") return;
    if (page === "catalog") {
      const item = creativeItems[index];
      if (!item || !inView(slots[index].cell, host)) return;
      host.focus({ preventScroll: true });
      moveCursor(index);
      onPickItem(item);
    } else if (index < hotbarSize) {
      moveCursor(index);
      onSelectHotbar(index);
    }
  };

  const layout = (snapshot, count) => {
    const width = gridWidth();
    const { container } = snapshot;
    host.classList.toggle("container", Boolean(container));
    belt.hidden = !inBackpack(snapshot);
    if (inBarrel(snapshot)) {
      storageControls.textContent = "Click: select hotbar or swap. Ctrl+click or Ctrl+Enter: move stack.";
    } else if (inBackpack(snapshot)) {
      storageControls.textContent = `Hover or use arrows. 1–${hotbarSize}: swap stacks. Left-click: move or swap.`;
    } else {
      storageControls.textContent = "Select a hotbar slot. Left-click below to move or swap.";
    }
    closeButton.textContent = container ? "×" : "X";
    closeButton.setAttribute("aria-label", container ? `Close ${container.title}` : "Close inventory");
    host.style.setProperty("--columns", width);
    host.style.setProperty("--rows", Math.ceil(count / width));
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
        if (event.ctrlKey && !event.shiftKey && !event.altKey && !event.metaKey && inBarrel(getInventorySnapshot())) {
          activate(index, "transfer");
        } else {
          activate(index, event.shiftKey ? "take-one" : "primary");
        }
      });
      cell.addEventListener("auxclick", (event) => {
        if (event.button !== 2 || event.shiftKey) return;
        event.preventDefault();
        event.stopPropagation();
        activate(index, "secondary");
      });
      slots.push({ cell, canvas });
    }
    const containerSize = container?.slots.length ?? 0;
    const inventoryStart = hotbarSize + containerSize;
    const cells = slots.slice(0, count).map((slot, index) => {
      slot.cell.classList.remove("selected");
      slot.cell.hidden = false;
      // Player storage uses absolute inventory indices; container slots start at zero.
      slot.inContainer = index >= hotbarSize && index < inventoryStart;
      if (slot.inContainer) slot.sourceIndex = index - hotbarSize;
      else slot.sourceIndex = index < hotbarSize ? index : index - containerSize;
      return slot.cell;
    });
    grid.replaceChildren(...cells);
    if (container) {
      containerTitle.textContent = container.title;
      cells[inventoryStart].before(inventoryLabel);
      if (container.furnace) {
        cells[hotbarSize].before(furnacePanel);
        furnaceCells.forEach((group, index) => group.appendChild(cells[hotbarSize + index]));
      } else {
        cells[hotbarSize].before(barrelLabel);
      }
    }
  };

  host.addEventListener("contextmenu", (event) => {
    if (page !== "catalog" && event.target !== search) event.preventDefault();
  });

  const sync = (previous) => {
    const snapshot = getInventorySnapshot();
    if (!snapshot.inventory_open) {
      if (previous?.inventory_open) {
        host.hidden = true;
        clearNotice();
      }
      return;
    }
    const opening = !previous?.inventory_open || previous.game_mode !== snapshot.game_mode ||
      previous.field_map !== snapshot.field_map ||
      Boolean(previous.container) !== Boolean(snapshot.container) ||
      Boolean(previous.container?.furnace) !== Boolean(snapshot.container?.furnace);
    if (opening) {
      host.hidden = false;
      panel.hidden = Boolean(snapshot.field_map);
      mapPanel.hidden = !snapshot.field_map;
      if (snapshot.field_map) {
        page = "map";
        releaseCursor();
        clearNotice();
        drawFieldMap(mapPanel, snapshot.field_map);
        host.scrollTop = 0;
        host.focus({ preventScroll: true });
      } else {
        showPage(false);
      }
    } else if (page !== "catalog" && page !== "map") {
      render(snapshot, previous);
    }
  };

  const render = (snapshot, previous) => {
    const count = page === "catalog" ? creativeSlotCount : storageSize(snapshot);
    if (!previous) layout(snapshot, count);
    syncBelt(snapshot, previous);
    const furnace = snapshot.container?.furnace;
    if (furnace) {
      if (furnaceLabel.textContent !== furnace.label) furnaceLabel.textContent = furnace.label;
      if (progress.value !== furnace.progress) progress.value = furnace.progress;
      const remaining = `${Math.ceil(furnace.burn_seconds)}s`;
      if (burnTime.textContent !== remaining) burnTime.textContent = remaining;
    }
    let stacksChanged = false;
    for (let i = 0; i < count; i += 1) {
      const item = itemAt(snapshot, i);
      const before = previous && itemAt(previous, i);
      if (previous && sameSlotImage(item, before)) continue;
      if (!previous || !sameStack(item, before)) stacksChanged = true;
      drawItemSlot(slots[i].canvas, textures, item, { alpha: false });
    }
    if (page === "catalog") return;
    if (page === "crafting" && stacksChanged) syncRecipes();
    const selected = snapshot.selected_hotbar_index;
    if (previous?.selected_hotbar_index !== selected) {
      if (previous) slots[previous.selected_hotbar_index].cell.classList.remove("selected");
      slots[selected].cell.classList.add("selected");
      navigateTo(selected);
    } else if (!sameStack(itemAt(snapshot, cursor), itemAt(previous, cursor))) {
      nameLabel.textContent = itemDisplayName(itemAt(snapshot, cursor));
    }
  };

  const step = (dx, dy) => {
    const snapshot = getInventorySnapshot();
    const width = gridWidth();
    if (page === "catalog") {
      const position = catalogResults.indexOf(cursor);
      const column = position % width + dx;
      if (position < 0 || column < 0 || column >= width) return;
      const next = catalogResults[position + dx + dy * width];
      if (next !== undefined) navigateTo(next, true);
      return;
    }
    const { inContainer, sourceIndex } = slots[cursor];
    if (snapshot.container?.furnace) {
      const storageStart = hotbarSize + snapshot.container.slots.length;
      if (inContainer && dx) {
        const next = cursor + dx;
        if (next >= hotbarSize && next < storageStart) navigateTo(next, true);
        return;
      }
      // At the uneven row, follow the nearest visible slot across the gap.
      const intoFurnace = (dy > 0 && cursor < hotbarSize) ||
        (dy < 0 && cursor >= storageStart && cursor < storageStart + width);
      if (inContainer || intoFurnace) {
        const start = inContainer ? (dy < 0 ? 0 : storageStart) : hotbarSize;
        const end = inContainer ? start + width : storageStart;
        const left = slots[cursor].cell.offsetLeft;
        const distance = (index) => Math.abs(left - slots[index].cell.offsetLeft);
        let nearest = start;
        for (let i = start + 1; i < end; i += 1) {
          if (distance(i) < distance(nearest)) nearest = i;
        }
        navigateTo(nearest, true);
        return;
      }
    }
    const column = sourceIndex % width + dx;
    if (column < 0 || column >= width) return;
    const next = cursor + dx + dy * width;
    if (next >= 0 && next < (page === "crafting" ? hotbarSize : storageSize(snapshot))) navigateTo(next, true);
  };

  const pressHotbarKey = (snapshot, index) => {
    if (snapshot.inventory_open && inBackpack(snapshot) && cursorInput) {
      const slot = cursorInput === "keyboard" ? slots[cursor] : slots.find(({ cell }) => cell.matches(":hover"));
      if (slot && slot.sourceIndex >= hotbarSize) {
        swapStorage(slot.sourceIndex, index);
        return;
      }
    }
    onSelectHotbar(index);
  };

  const onKeyDown = (event) => {
    const { code } = event;
    let target = event.target;
    const snapshot = getInventorySnapshot();
    const open = snapshot.inventory_open;
    if (open && (page === "crafting" || page === "catalog")) {
      if (target === search) {
        // Leave editing, including IME candidate selection, to the native input.
        event.stopImmediatePropagation();
        if (event.isComposing || event.keyCode === 229) return;
        if (event.key === "Enter") {
          event.preventDefault();
          if (event.repeat || event.shiftKey || event.altKey || event.ctrlKey || event.metaKey) return;
          if (page === "crafting") recipeResults[0]?.action.focus();
          else if (catalogResults.length) {
            host.focus({ preventScroll: true });
            navigateTo(cursor);
          }
        }
        if (code !== "Escape") return;
      }
      if (code === "Escape" && (searchBar.contains(target) || search.value || event.repeat)) {
        event.stopImmediatePropagation();
        event.preventDefault();
        if (event.repeat) return;
        if (search.value) {
          search.value = "";
          filterResults();
        }
        (page === "crafting" ? secondButton : host).focus({ preventScroll: true });
        return;
      }
    }
    // Native buttons repeat Enter even when a modifier is held.
    if (event.repeat && event.key === "Enter" && host.contains(target)) {
      event.preventDefault();
      event.stopImmediatePropagation();
      return;
    }
    if (code !== "Escape") {
      if (snapshot.field_map && code !== "KeyM") return;
      if (event.isComposing || event.keyCode === 229 || event.altKey || event.metaKey) return;
      if (event.ctrlKey && !(open && target === host && inBarrel(snapshot) &&
        (code === "Enter" || code === "NumpadEnter"))) return;
      if (!host.contains(target) &&
        (target.isContentEditable || target.matches("input, textarea, select, button"))) return;
    }
    if (target === beltAction && !event.shiftKey && (code.startsWith("Arrow") || code.startsWith("Digit"))) {
      host.focus({ preventScroll: true });
      target = host;
    }
    if (code.startsWith("Digit")) {
      if (event.repeat || event.defaultPrevented || !canUseItems() ||
        (open && (event.shiftKey || target !== host))) return;
      const digit = Number(code.slice(5));
      if (!Number.isInteger(digit) || digit < 1 || digit > hotbarSize) return;
      pressHotbarKey(snapshot, digit - 1);
    } else if (code !== "Escape" && event.shiftKey) {
      return;
    } else if (code === "KeyM") {
      if (event.repeat || event.defaultPrevented || designer) return;
      if (snapshot.field_map) onToggle();
      else if (open || !onOpenFieldMap(target)) return;
    } else if (code === "KeyE") {
      if (event.repeat || !canUseItems() || (!open && snapshot.game_mode === "spectator")) return;
      onToggle();
    } else if (!open) {
      return;
    } else if (code === "Escape" || (code === "KeyX" && snapshot.container)) {
      onToggle();
    } else if (page === "crafting" && (code === "ArrowDown" || code === "ArrowUp")) {
      const index = recipeResults.findIndex(({ action }) => action === target);
      if (code === "ArrowDown") recipeResults[index + 1]?.action.focus();
      else (recipeResults[index - 1]?.action ?? secondButton).focus();
    } else if (target === firstButton || target === secondButton) {
      if (code === "ArrowLeft" || code === "ArrowRight") {
        if (!event.repeat) showPage(code === "ArrowRight", true);
      } else if (code === "ArrowDown") {
        host.focus({ preventScroll: true });
        if (page !== "catalog" || catalogResults.length) navigateTo(cursor);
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
          if (!event.repeat) activate(cursor, event.ctrlKey ? "transfer" : "primary");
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
    showLabel: (text) => {
      clearTimeout(noticeTimer);
      notice.textContent = text;
      noticeTimer = setTimeout(clearNotice, 2000);
    },
    dispose: () => {
      clearNotice();
      window.removeEventListener("keydown", onKeyDown, { capture: true });
      host.remove();
    },
  };
}

export { createInventoryUI };
