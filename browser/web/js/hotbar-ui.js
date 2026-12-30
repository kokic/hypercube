import { drawItemSlot, ICON_DEFAULT_CANVAS_SIZE, itemDisplayName, sameSlotImage } from "./item-icons.js";
import { createSurvivalHud } from "./survival-hud.js";

// Widgets atlas metadata (pixel coords in the 256x256 source image).
const HOTBAR_BG = { x: 0, y: 0, width: 182, height: 22 };
const SELECTOR_BG = { x: 0, y: 22, width: 24, height: 24 };
const WIDGETS_BASE_SIZE = 256;
// Icon rendering: base geometry is authored for 32x32; canvas can be larger for sharper pixels.
const ICON_CANVAS_SIZE = ICON_DEFAULT_CANVAS_SIZE;
// Visual size in the UI (CSS pixels).
const ICON_DISPLAY_SIZE = 20;
const HOTBAR_WIDTH = "min(76vw, clamp(220px, 45vw, 460px))";
const HOTBAR_BOTTOM = "12px";
// Chat results linger during play. Reserve room for both meter rows and the item label.
export const HOTBAR_CLEARANCE = `calc(${HOTBAR_BOTTOM} + ${HOTBAR_WIDTH} * ${HOTBAR_BG.height + 18} / ${HOTBAR_BG.width} + 26px)`;

// Crop the widgets atlas into a data URL for CSS backgrounds.
function createCroppedDataUrl(img, crop) {
  const scale = img.width / WIDGETS_BASE_SIZE;
  const canvas = document.createElement("canvas");
  canvas.width = crop.width;
  canvas.height = crop.height;
  const ctx = canvas.getContext("2d", { alpha: true });

  ctx.drawImage(
    img,
    crop.x * scale,
    crop.y * scale,
    crop.width * scale,
    crop.height * scale,
    0,
    0,
    crop.width,
    crop.height,
  );
  return canvas.toDataURL();
}

// Fetch and decode the widgets atlas image.
async function loadWidgetsImage(url) {
  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`Failed to load widgets.png (${response.status})`);
  }
  const blob = await response.blob();
  const img = new Image();
  await new Promise((resolve, reject) => {
    img.onload = resolve;
    img.onerror = reject;
    img.src = URL.createObjectURL(blob);
  });
  return img;
}

// Positive modulus for wrapping selection indices.
function mod(n, m) {
  return ((n % m) + m) % m;
}

// Create the hotbar DOM + canvas-based item icons.
function createHotbarUI({
  parent = document.body,
  canvas = null,
  canSelect,
  onSelect,
  getInventorySnapshot,
  textures,
  slotCount,
  widgetsUrl = new URL("../assets/images/gui/widgets.png", import.meta.url).toString(),
} = {}) {
  const host = document.createElement("div");
  host.className = "mc-hotbar";
  const root = host.attachShadow({ mode: "open" });

  // Shadow DOM template for background, selector, and item canvases.
  root.innerHTML = `
    <style>
      :host {
        --hotbar-width: ${HOTBAR_WIDTH};
        --mc-ui-hotbar-background-img-width: ${HOTBAR_BG.width};
        --mc-ui-hotbar-background-img-height: ${HOTBAR_BG.height};
        --mc-ui-hotbar-selector-background-img-width: ${SELECTOR_BG.width};
        --mc-ui-hotbar-selector-background-img-height: ${SELECTOR_BG.height};
        --mc-ui-hotbar-item-cell-width: ${ICON_DISPLAY_SIZE};
        --mc-ui-hotbar-item-cell-height: ${ICON_DISPLAY_SIZE};
        --mc-ui-hotbar-scale-factor-per-pixel: calc(
          var(--hotbar-width) / var(--mc-ui-hotbar-background-img-width)
        );
        --offset: 0;

        position: fixed;
        display: block;
        left: 50%;
        bottom: ${HOTBAR_BOTTOM};
        transform: translateX(-50%);
        pointer-events: none;
        z-index: 5;
        width: var(--hotbar-width);
        height: calc(var(--mc-ui-hotbar-scale-factor-per-pixel) * var(--mc-ui-hotbar-background-img-height));
      }

      .hotbar-background {
        position: relative;
        width: var(--hotbar-width);
        height: calc(var(--mc-ui-hotbar-scale-factor-per-pixel) * var(--mc-ui-hotbar-background-img-height));
        background-image: var(--mc-hotbar-bg-image);
        background-size: 100% 100%;
        background-repeat: no-repeat;
        image-rendering: pixelated;
        image-rendering: crisp-edges;
        opacity: 0.85;
        filter: drop-shadow(0 2px 6px rgba(0, 0, 0, 0.4));
      }

      .selector-background {
        position: absolute;
        --width-one-pixel: var(--mc-ui-hotbar-scale-factor-per-pixel);
        --height-one-pixel: calc(100% / var(--mc-ui-hotbar-background-img-height));
        width: calc(var(--width-one-pixel) * var(--mc-ui-hotbar-selector-background-img-width));
        height: calc(var(--width-one-pixel) * var(--mc-ui-hotbar-selector-background-img-height));
        top: calc((var(--mc-ui-hotbar-background-img-height) - var(--mc-ui-hotbar-selector-background-img-height)) * var(--height-one-pixel) / 2);
        left: calc(var(--offset) * var(--mc-ui-hotbar-item-cell-width) * var(--width-one-pixel) - var(--width-one-pixel));
        background-image: var(--mc-hotbar-selector-image);
        background-size: 100% 100%;
        background-repeat: no-repeat;
        image-rendering: pixelated;
        image-rendering: crisp-edges;
        filter: drop-shadow(0 0 4px rgba(0, 0, 0, 0.5));
        z-index: 2;
      }

      .hotbar-items {
        position: absolute;
        left: 0;
        top: 0;
        width: var(--hotbar-width);
        height: calc(var(--mc-ui-hotbar-scale-factor-per-pixel) * var(--mc-ui-hotbar-background-img-height));
        pointer-events: none;
        z-index: 3;
      }

      .hotbar-item {
        position: absolute;
        --width-one-pixel: var(--mc-ui-hotbar-scale-factor-per-pixel);
        --height-one-pixel: calc(100% / var(--mc-ui-hotbar-background-img-height));
        width: calc(var(--mc-ui-hotbar-item-cell-width) * var(--width-one-pixel));
        height: calc(var(--mc-ui-hotbar-item-cell-height) * var(--width-one-pixel));
        top: calc(3 * var(--height-one-pixel));
        left: calc((var(--slot-index) * var(--mc-ui-hotbar-item-cell-width) + 1) * var(--width-one-pixel));
        display: block;
        image-rendering: pixelated;
        image-rendering: crisp-edges;
      }

      .belt-lantern {
        position: absolute;
        right: calc(100% + 4 * var(--mc-ui-hotbar-scale-factor-per-pixel));
        bottom: 0;
        height: 100%;
        background: rgba(0, 0, 0, 0.45);
        border-radius: 3px;
        image-rendering: pixelated;
      }

      .hotbar-overlay {
        position: absolute;
        bottom: calc(100% + 3 * var(--mc-ui-hotbar-scale-factor-per-pixel));
        width: 100%;
      }
      .vitals:not([hidden]) {
        display: grid;
        grid-template-columns: repeat(2, calc(84 * var(--mc-ui-hotbar-scale-factor-per-pixel)));
        justify-content: space-between;
        row-gap: var(--mc-ui-hotbar-scale-factor-per-pixel);
      }
      .vitals canvas {
        width: 100%;
        image-rendering: pixelated;
      }
      .vitals canvas:first-child { grid-column: 2; }

      .hotbar-label {
        position: absolute;
        left: calc(((var(--offset) + 0.5) * var(--mc-ui-hotbar-item-cell-width) + 1) * var(--mc-ui-hotbar-scale-factor-per-pixel));
        bottom: calc(100% + 4px);
        transform: translateX(-50%);
        color: #ffffff;
        font: 12px/1.2 monospace;
        padding: 2px 6px;
        background: rgba(0, 0, 0, 0.45);
        border-radius: 3px;
        text-shadow: 0 2px 4px rgba(0, 0, 0, 0.7);
        pointer-events: none;
        white-space: nowrap;
        opacity: 1;
      }
      .hotbar-label.hidden {
        opacity: 0;
      }
      .hotbar-label.fadeout {
        transition: opacity 0.5s;
        opacity: 0;
      }
      .hotbar-label.hurt-fadeout {
        transition: opacity 0.2s 0.7s;
        opacity: 0;
      }
    </style>
    <div class="hotbar-background"></div>
    <div class="selector-background"></div>
    <div class="hotbar-items"></div>
    <canvas class="belt-lantern" aria-label="Belt lantern equipped" hidden></canvas>
    <div class="hotbar-overlay">
      <div class="hotbar-label hidden"></div>
      <div class="vitals" hidden></div>
    </div>
  `;

  parent.appendChild(host);

  const itemsRoot = root.querySelector(".hotbar-items");
  const beltIcon = root.querySelector(".belt-lantern");
  beltIcon.width = beltIcon.height = ICON_CANVAS_SIZE;
  const nameLabel = root.querySelector(".hotbar-label");
  let nameFadeTimer = null;
  let damageHint;
  const itemCanvases = [];
  for (let i = 0; i < slotCount; i += 1) {
    const canvas = document.createElement("canvas");
    canvas.width = ICON_CANVAS_SIZE;
    canvas.height = ICON_CANVAS_SIZE;
    canvas.className = "hotbar-item";
    canvas.style.setProperty("--slot-index", `${i}`);
    itemsRoot.appendChild(canvas);
    itemCanvases.push(canvas);
  }

  const setLabel = (text) => {
    nameLabel.textContent = text;
    nameLabel.classList.toggle("hidden", !text);
    nameLabel.classList.remove("fadeout", "hurt-fadeout");
  };

  const showLabel = (text) => {
    clearTimeout(nameFadeTimer);
    damageHint = undefined;
    setLabel(text);
    nameFadeTimer = text ? setTimeout(() => {
      nameFadeTimer = null;
      nameLabel.classList.add("fadeout");
    }, 2000) : null;
  };

  const syncVitals = createSurvivalHud(root.querySelector(".vitals"), (hint, alive) => {
    // Only ongoing damage can take over once an item or interaction label expires.
    if (nameFadeTimer !== null) return;
    if (!alive && (damageHint || nameLabel.classList.contains("hurt-fadeout"))) {
      setLabel("");
    } else if (hint !== damageHint) {
      if (hint) setLabel(`Hurt: ${hint}`);
      else nameLabel.classList.add("hurt-fadeout");
    }
    damageHint = hint;
  });

  const sync = (previous) => {
    const { inventory_slots: slots, selected_hotbar_index: selected, belt_lantern: lantern } = getInventorySnapshot();
    if (!sameSlotImage(previous?.belt_lantern, lantern)) {
      beltIcon.hidden = !lantern;
      drawItemSlot(beltIcon, textures, lantern);
    }
    for (let i = 0; i < slotCount; i += 1) {
      if (previous && sameSlotImage(previous.inventory_slots[i], slots[i])) continue;
      drawItemSlot(itemCanvases[i], textures, slots[i], { offsetY: -3 / ICON_DISPLAY_SIZE });
    }
    const moved = previous?.selected_hotbar_index !== selected;
    if (moved) host.style.setProperty("--offset", `${selected}`);
    if (moved || previous.inventory_slots[selected]?.name !== slots[selected]?.name) {
      showLabel(itemDisplayName(slots[selected]));
    }
  };

  const onWheel = (event) => {
    if (!canSelect()) return;
    const snapshot = getInventorySnapshot();
    if (!snapshot.inventory_open) {
      if (canvas && document.pointerLockElement && document.pointerLockElement !== canvas) return;
      if (canvas && !document.pointerLockElement && event.target !== canvas && event.target !== document.body) {
        return;
      }
    }
    event.preventDefault();
    const step = Math.sign(event.deltaY);
    if (step) onSelect(mod(snapshot.selected_hotbar_index + step, slotCount));
  };

  const onInventoryClick = (event) => {
    // The inventory backdrop covers the hotbar. Never pick through the item grid.
    if (!canSelect() || !getInventorySnapshot().inventory_open || !event.target.matches(".mc-inventory")) return;
    const { top, bottom } = host.getBoundingClientRect();
    if (event.clientY < top || event.clientY >= bottom) return;
    const index = itemCanvases.findIndex((slot) => {
      const { left, right } = slot.getBoundingClientRect();
      return event.clientX >= left && event.clientX < right;
    });
    if (index !== -1) onSelect(index);
  };

  window.addEventListener("wheel", onWheel, { passive: false });
  parent.addEventListener("click", onInventoryClick);

  const dispose = () => {
    window.removeEventListener("wheel", onWheel);
    parent.removeEventListener("click", onInventoryClick);
    clearTimeout(nameFadeTimer);
    host.remove();
  };

  // Load and apply hotbar background sprites.
  const loadImages = async () => {
    const img = await loadWidgetsImage(widgetsUrl);
    const bgUrl = createCroppedDataUrl(img, HOTBAR_BG);
    const selectorUrl = createCroppedDataUrl(img, SELECTOR_BG);
    host.style.setProperty("--mc-hotbar-bg-image", `url(${bgUrl})`);
    host.style.setProperty("--mc-hotbar-selector-image", `url(${selectorUrl})`);
  };

  return { sync, syncVitals, showLabel, dispose, loadImages };
}

export {
  createHotbarUI,
};
