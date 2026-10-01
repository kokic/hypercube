import { createChunkMeshes } from "./chunk-meshes.js";
import { createBiomeTints } from "./biome-tints.js";
import { createVisibleMeshes } from "./visible-meshes.js";
import { getShaderSource } from "virtual:mooncraft-shader";
import { createGpuRenderer } from "../../../cubical/webgpu/renderer.js";
import { initializeItemIcons } from "./item-icons.js";
import {
  createPlayerController,
} from "./player-controller.js";
import { createHotbarUI } from "./hotbar-ui.js";
import { createInventoryUI } from "./inventory-ui.js";
import { createChatUI } from "./chat-ui.js";
import { createBlueprintFs } from "./blueprint-fs.js";
import { createPauseMenu } from "./pause-menu.js";
import { createBlockAtlasTexture } from "./block-textures.js";
import {
  mcCameraFromYawPitchInto as cameraFromYawPitchInto,
  mcMat4Perspective as mat4Perspective,
  mcMat4LookAt as mat4LookAt,
  mcMat4Mul as mat4Mul,
} from "virtual:mooncraft-camera";

const UPDATE_LABEL = window.mcUpdateLabel;
const DEFAULT_MESH_SECTION_SIZE = 8;

function getBlockOutlineDesc(internalId) {
  return window.mcGetBlockOutlineDesc(internalId);
}

function getBlockIdAtOrDefault(wx, wy, wz, fallbackId) {
  const value = window.mcGetBlockId(wx, wy, wz);
  const num = Number(value);
  return Number.isFinite(num) ? num : fallbackId;
}

function setBlockIdAt(wx, wy, wz, id) {
  const value = window.mcSetBlockId(wx, wy, wz, id);
  if (!Array.isArray(value)) {
    throw new Error("mcSetBlockId returned non-array");
  }
  return value;
}

function createOutlineBuffer(gpu, bounds = { min: [0, 0, 0], max: [1, 1, 1] }, pad = {
  sx: 0,
  sy: 0,
  sz: 0,
  ex: 0,
  ey: 0,
  ez: 0,
}) {
  const sX = bounds.min[0] - pad.sx;
  const sY = bounds.min[1] - pad.sy;
  const sZ = bounds.min[2] - pad.sz;
  const eX = bounds.max[0] + pad.ex;
  const eY = bounds.max[1] + pad.ey;
  const eZ = bounds.max[2] + pad.ez;
  const lines = new Float32Array([
    sX, sY, sZ, eX, sY, sZ,
    eX, sY, sZ, eX, sY, eZ,
    eX, sY, eZ, sX, sY, eZ,
    sX, sY, eZ, sX, sY, sZ,

    sX, eY, sZ, eX, eY, sZ,
    eX, eY, sZ, eX, eY, eZ,
    eX, eY, eZ, sX, eY, eZ,
    sX, eY, eZ, sX, eY, sZ,

    sX, sY, sZ, sX, eY, sZ,
    eX, sY, sZ, eX, eY, sZ,
    eX, sY, eZ, eX, eY, eZ,
    sX, sY, eZ, sX, eY, eZ,
  ]);
  const buffer = gpu.buffer(lines);
  return { buffer, count: lines.length / 3 };
}

function normalizeChunkData(data, fallback = null) {
  if (!data) return fallback;
  if (Array.isArray(data)) return data;
  if (data instanceof Uint32Array || typeof data.length === "number") {
    return Array.from(data);
  }
  return fallback;
}

function createCanvas() {
  const canvas = document.createElement("canvas");
  canvas.tabIndex = 0;
  document.body.appendChild(canvas);
  canvas.style.width = "100vw";
  canvas.style.height = "100vh";
  return canvas;
}

function resizeCanvas(gpu, canvas) {
  const dpr = window.devicePixelRatio || 1;
  const limit = gpu.device.limits.maxTextureDimension2D;
  const width = Math.max(1, Math.min(limit, Math.floor(canvas.clientWidth * dpr)));
  const height = Math.max(1, Math.min(limit, Math.floor(canvas.clientHeight * dpr)));
  if (canvas.width !== width || canvas.height !== height) {
    canvas.width = width;
    canvas.height = height;
  }
  return { width: canvas.width, height: canvas.height };
}

function drawMeshPart(gpu, kind, part, uniforms, atlas, tint, blend = false) {
  gpu.draw(kind, [part.positionBuffer, part.colorBuffer, part.uvBuffer], part.count,
    uniforms, atlas, tint, { blend });
}

async function renderTestChunk({
  blockRegistry,
  textures,
  chunkSize,
  designer = false,
  onSaveAndQuit,
}) {
  const { mcUpVector: UP_VECTOR } = window;
  const cameraFromYawPitch = (out, px, py, pz, yaw, pitch) => {
    cameraFromYawPitchInto(
      out.position,
      out.direction,
      out.center,
      px,
      py,
      pz,
      yaw,
      pitch,
    );
    return out;
  };
  const canvas = createCanvas();
  let gpu;
  try {
    gpu = await createGpuRenderer(canvas, getShaderSource, ["world", "leaf", "water", "outline", "sky", "gltf"]);
    await initializeItemIcons();
  } catch (error) {
    gpu?.dispose(); canvas.remove(); throw error;
  }
  const outlineCache = new Map();
  const getOutlineBuffer = (bounds) => {
    const key = `${bounds.min.join(",")}|${bounds.max.join(",")}`;
    const cached = outlineCache.get(key);
    if (cached) return cached;
    const buffer = createOutlineBuffer(gpu, bounds);
    outlineCache.set(key, buffer);
    return buffer;
  };
  if (typeof onSaveAndQuit !== "function") {
    throw new Error("Save and quit callback is unavailable");
  }
  const size = chunkSize ?? 16;
  // Hotbar size and index clamping are owned by the MoonBit player runtime.
  const hotbarSlotCount = Number(window.mcHotbarSlotCount ?? 9);
  const clampHotbarIndex = (index) => window.mcClampHotbarIndex(index);
  const meshStore = createChunkMeshes(gpu, textures);
  const chunkMeshes = meshStore.meshes;
  const rawAirLongId = Number(window.mcAirInternalId ?? 0);
  const airLongId = Number.isFinite(rawAirLongId) ? rawAirLongId : 0;
  const meshSectionRaw = Number(window.mcChunkSectionSize ?? DEFAULT_MESH_SECTION_SIZE);
  const meshSectionSize = Number.isFinite(meshSectionRaw)
    ? Math.max(1, Math.floor(meshSectionRaw))
    : DEFAULT_MESH_SECTION_SIZE;
  const blockAtlas = createBlockAtlasTexture(gpu, textures);
  const gltfEntityRenderer = window.mcCreateGltfRenderer(
    gpu,
    Array.isArray(window.mcGltfEntities) ? window.mcGltfEntities : [],
    window.mcSampleWorldLight,
  );
  window.mcGltfEntityApi = {
    setAnimation(entityId, clip) {
      return window.mcGltfSetAnimation(gltfEntityRenderer, entityId, clip);
    },
    setTexture(entityId, path) {
      return window.mcGltfSetTexture(gltfEntityRenderer, entityId, path);
    },
    setRotationQuat(entityId, x, y, z, w) {
      return window.mcGltfSetRotation(gltfEntityRenderer, entityId, x, y, z, w);
    },
    setYaw(entityId, yaw) {
      return window.mcGltfSetYaw(gltfEntityRenderer, entityId, yaw);
    },
    setScale(entityId, x, y, z) {
      return window.mcGltfSetScale(gltfEntityRenderer, entityId, x, y, z);
    },
    lookAtXz(entityId, x, z) {
      return window.mcGltfLookAtXz(gltfEntityRenderer, entityId, x, z);
    },
    lookAtXyz(entityId, x, y, z) {
      return window.mcGltfLookAtXyz(gltfEntityRenderer, entityId, x, y, z);
    },
    getEntityIds() {
      return window.mcGltfEntityIds(gltfEntityRenderer);
    },
    getInstanceCount() {
      return window.mcGltfEntityCount(gltfEntityRenderer);
    },
  };
  const biomeTints = createBiomeTints(gpu, textures, size);
  const biomeTintState = biomeTints.state;

  // Sky palette. The horizon matches the fog color so distant geometry fades
  // into the sky; below the horizon the gradient darkens into the void.
  const skyZenithColor = [0.30, 0.52, 0.92];
  const skyHorizonColor = [0.6, 0.8, 1.0];
  const skyVoidColor = [0.0, 0.0, 0.0];
  const skyUnderwaterZenithColor = [0.02, 0.05, 0.14];
  const skyUnderwaterHorizonColor = [0.10, 0.25, 0.48];
  const drawSky = (camera, fov, aspect, underwater) => {
    const dir = camera.direction;
    let rx = -dir[2];
    let rz = dir[0];
    const rlen = Math.hypot(rx, rz);
    if (rlen < 1e-5) {
      rx = 1;
      rz = 0;
    } else {
      rx /= rlen;
      rz /= rlen;
    }
    const ux = -rz * dir[1];
    const uy = rz * dir[0] - rx * dir[2];
    const uz = rx * dir[1];
    const zenith = underwater ? skyUnderwaterZenithColor : skyZenithColor;
    const horizon = underwater ? skyUnderwaterHorizonColor : skyHorizonColor;
    gpu.draw("sky", [], 3, {
      right: [rx, 0, rz, Math.tan(fov * 0.5)], up: [ux, uy, uz, aspect],
      forward: dir, zenith, horizon, voidColor: skyVoidColor,
    });
  };

  const getBlockId = (wx, wy, wz) =>
    getBlockIdAtOrDefault(wx, wy, wz, airLongId);
  const player = createPlayerController({ canvas });
  let currentGameFrame = {
    player: player.state,
    inventory: typeof window.mcPlayerInventorySnapshot === "function"
      ? window.mcPlayerInventorySnapshot()
      : null,
  };
  let syncInventorySnapshot = () => { };
  let lastFrameTime = performance.now();
  const getInventorySnapshot = () => currentGameFrame?.inventory ?? null;
  const getRenderDistance = () => {
    const value = Number(currentGameFrame?.render_distance);
    return Number.isInteger(value) && value >= 0
      ? value
      : (window.mcRenderDistance ?? 2);
  };
  // Game mode is normalized by the MoonBit player runtime; the snapshot is the
  // single source of truth.
  const getGameMode = () => getInventorySnapshot()?.game_mode ?? "creative";

  const debugHud = document.createElement("div");
  debugHud.style.position = "fixed";
  debugHud.style.left = "8px";
  debugHud.style.top = "8px";
  debugHud.style.color = "#ffffff";
  debugHud.style.font = "12px monospace";
  debugHud.style.background = "rgba(0, 0, 0, 0.4)";
  debugHud.style.padding = "4px 6px";
  debugHud.style.whiteSpace = "pre-line";
  debugHud.style.pointerEvents = "none";
  document.body.appendChild(debugHud);

  const crosshair = document.createElement("div");
  crosshair.style.position = "fixed";
  crosshair.style.left = "50%";
  crosshair.style.top = "50%";
  crosshair.style.width = "14px";
  crosshair.style.height = "14px";
  crosshair.style.marginLeft = "-7px";
  crosshair.style.marginTop = "-7px";
  crosshair.style.pointerEvents = "none";
  crosshair.style.opacity = "0.85";
  crosshair.style.filter = "drop-shadow(0 0 1px rgba(0,0,0,0.8))";
  crosshair.style.background =
    "linear-gradient(#fff,#fff),linear-gradient(#fff,#fff)";
  crosshair.style.backgroundSize = "2px 14px,14px 2px";
  crosshair.style.backgroundPosition = "center,center";
  crosshair.style.backgroundRepeat = "no-repeat";
  document.body.appendChild(crosshair);

  const hotbar = createHotbarUI({ parent: document.body, canvas });
  hotbar.loadImages().catch((err) => {
    console.error("hotbar load failed", err);
  });
  window.mcHotbar = hotbar;

  const applyGameFrame = (frame) => {
    if (!frame?.chunk || !frame?.player || !frame?.inventory) {
      throw new Error("MoonBit game runtime emitted an invalid frame");
    }
    // Player pose is the only state that changes every frame; apply it cheaply.
    // Inventory/UI state only changes in response to JS events, so it is applied
    // by those event handlers rather than re-synced to the DOM every frame.
    currentGameFrame = frame;
    player.sync(frame.player);
    const cx = Math.floor(player.state.position[0] / size);
    const cz = Math.floor(player.state.position[2] / size);
    const renderDistance = getRenderDistance();
    biomeTints.update(cx, cz, renderDistance);
    meshStore.applyUpdates(frame.chunk);
  };

  const tickGame = (delta, active) => {
    const tick = window.mcTickGame;
    if (typeof tick !== "function") {
      throw new Error("MoonBit game runtime tick is unavailable");
    }
    player.applyIntent(active);
    applyGameFrame(tick(blockRegistry, delta));
  };

  const padItems = (items, limit) => {
    const out = Array.isArray(items)
      ? items.slice(0, typeof limit === "number" ? limit : items.length)
      : [];
    if (typeof limit === "number") {
      while (out.length < limit) out.push(null);
    }
    return out;
  };

  const cloneTextureRef = (value) => ({
    name: typeof value?.name === "string" ? value.name : "",
  });

  const cloneUiItem = (item) => {
    if (!item || typeof item !== "object") return null;
    return {
      name: typeof item.name === "string" ? item.name : window.mcAirName,
      kind: typeof item.kind === "string" ? item.kind : "flat",
      shape: typeof item.shape === "string" ? item.shape : "normal",
      material: typeof item.material === "string" ? item.material : "normal",
      category: typeof item.category === "string" ? item.category : "none",
      top: cloneTextureRef(item.top),
      side: cloneTextureRef(item.side),
      bottom: cloneTextureRef(item.bottom),
      texture: cloneTextureRef(item.texture),
    };
  };

  const normalizeUiHotbarItems = (items) =>
    padItems(Array.isArray(items) ? items.map(cloneUiItem) : [], hotbarSlotCount);

  const reportMissingTextures = (items, scope) => {
    if (!textures?.textureIndex) return;
    const missing = new Set();
    for (const item of items) {
      if (!item) continue;
      if (item.kind === "flat") {
        const name = item.texture?.name;
        if (name && !textures.textureIndex.has(name)) missing.add(name);
      } else if (item.kind === "block") {
        const names = [
          item.top?.name,
          item.side?.name,
          item.bottom?.name,
        ];
        for (const name of names) {
          if (name && !textures.textureIndex.has(name)) missing.add(name);
        }
      }
    }
    if (missing.size > 0) {
      console.warn(`[textures] missing names in ${scope}:`, Array.from(missing));
    }
  };

  const initialInventorySnapshot = getInventorySnapshot();
  const restoredHotbarSlots = Array.isArray(initialInventorySnapshot?.hotbar_slots)
    ? initialInventorySnapshot.hotbar_slots
    : [];
  const hasRestoredHotbar = restoredHotbarSlots.some((slot) => slot != null);
  let hotbarViewItems = padItems(
    hasRestoredHotbar
      ? restoredHotbarSlots
      : (window.mcCollectHotbarItems?.() ?? []),
    hotbarSlotCount,
  );
  const isInventoryOpen = () => getInventorySnapshot()?.inventory_open === true;
  window.mcInventoryOpen = isInventoryOpen();
  const chat = createChatUI({
    parent: document.body,
    canOpen: () => !isInventoryOpen(),
    onOpen: () => {
      if (document.pointerLockElement) document.exitPointerLock();
      crosshair.style.display = "none";
    },
    onClose: () => {
      if (isInventoryOpen()) return;
      crosshair.style.display = "block";
      canvas.focus();
      canvas.requestPointerLock();
    },
    onSubmit: (text) => {
      if (!text.trimStart().startsWith("/")) return null;
      const handled = blueprintFs.handleCommand(text);
      if (handled) return handled;
      const executeCommand = window.mcExecuteCommand;
      const result = executeCommand(text);
      return {
        success: result?.success === true,
        message: typeof result?.message === "string"
          ? result.message
          : "Command did not return a result",
      };
    },
  });
  const blueprintFs = createBlueprintFs({
    getPlacementTarget: () => {
      cameraFromYawPitch(
        raycastCamera,
        player.state.position[0],
        player.state.position[1] + 1.65,
        player.state.position[2],
        player.state.yaw,
        player.state.pitch,
      );
      const hit = raycastBlocks(raycastCamera.position, raycastCamera.direction, 8);
      if (!hit) return null;
      const prev = hit.prev;
      return prev ? Array.from(prev).map(Number) : null;
    },
  });
  const uiItemsByName = new Map();
  const uiItemKey = (name, category) => `${category ?? "none"}:${name ?? ""}`;
  const indexUiItems = (items) => {
    if (!Array.isArray(items)) return;
    for (const entry of items) {
      const item = cloneUiItem(entry);
      if (!item) continue;
      const key = uiItemKey(item.name, item.category);
      if (!uiItemsByName.has(key)) {
        uiItemsByName.set(key, item);
      }
      if (item.name && item.category !== "none") {
        const fallbackKey = uiItemKey(item.name, "none");
        if (!uiItemsByName.has(fallbackKey)) {
          uiItemsByName.set(fallbackKey, item);
        }
      }
    }
  };
  const resolveSavedHotbarItem = (entry) => {
    if (!entry || typeof entry !== "object") return null;
    if (typeof entry.kind === "string" &&
      typeof entry.shape === "string" &&
      typeof entry.material === "string") {
      return cloneUiItem(entry);
    }
    const name = typeof entry.name === "string" ? entry.name : "";
    if (name.length === 0) return null;
    const category = typeof entry.category === "string" ? entry.category : "none";
    const exact = uiItemsByName.get(uiItemKey(name, category));
    if (exact) return cloneUiItem(exact);
    const byBlock = uiItemsByName.get(uiItemKey(name, "block"));
    if (byBlock) return cloneUiItem(byBlock);
    const byItem = uiItemsByName.get(uiItemKey(name, "item"));
    if (byItem) return cloneUiItem(byItem);
    const byNone = uiItemsByName.get(uiItemKey(name, "none"));
    return byNone ? cloneUiItem(byNone) : null;
  };

  const getSelectedHotbarIndex = () =>
    clampHotbarIndex(getInventorySnapshot()?.selected_hotbar_index ?? 0);

  const setHotbarItems = (items, writeRuntime = true) => {
    hotbarViewItems = normalizeUiHotbarItems(
      Array.isArray(items)
        ? items.map((entry) => resolveSavedHotbarItem(entry))
        : [],
    );
    indexUiItems(hotbarViewItems);
    reportMissingTextures(hotbarViewItems, "hotbar");
    if (typeof hotbar.setItems === "function") {
      hotbar.setItems(hotbarViewItems, textures);
    }
    if (writeRuntime && typeof window.mcSetPlayerHotbarSlot === "function") {
      hotbarViewItems.forEach((item, index) => {
        window.mcSetPlayerHotbarSlot(index, item?.name ?? "", item?.category ?? "");
      });
    }
  };

  const setHotbarItem = (index, item) => {
    const slot = clampHotbarIndex(index);
    const value = resolveSavedHotbarItem(item);
    if (value && value.category == null) {
      console.error("[hotbar] missing category on item", item);
      return;
    }
    hotbarViewItems[slot] = value;
    indexUiItems([value]);
    if (typeof hotbar.setItem === "function") {
      hotbar.setItem(slot, value, textures);
    } else if (typeof hotbar.setItems === "function") {
      hotbar.setItems(hotbarViewItems, textures);
    }
    if (typeof window.mcSetPlayerHotbarSlot === "function") {
      window.mcSetPlayerHotbarSlot(slot, value?.name ?? "", value?.category ?? "");
    }
  };

  const selectHotbarIndex = (index) => {
    const slot = clampHotbarIndex(index);
    const snapshot = typeof window.mcSelectPlayerHotbar === "function"
      ? window.mcSelectPlayerHotbar(slot)
      : null;
    const selected = clampHotbarIndex(snapshot?.selected_hotbar_index ?? slot);
    if (typeof hotbar.select === "function") {
      hotbar.select(selected);
    } else {
      window.mcHotbarSelectedIndex = selected;
    }
  };

  const inventoryColumns = window.mcInventoryGridX ?? 9;
  const inventoryRows = window.mcInventoryGridY ?? 6;
  const inventoryItems = padItems(
    window.mcCollectInventoryItems?.() ?? [],
    inventoryColumns * inventoryRows,
  );
  indexUiItems(inventoryItems);
  setHotbarItems(hotbarViewItems);
  let setInventoryOpen = (open) => {
    window.mcInventoryOpen = open === true;
  };
  reportMissingTextures(inventoryItems, "inventory");
  const inventory = createInventoryUI({
    parent: document.body,
    textures,
    items: inventoryItems,
    columns: inventoryColumns,
    rows: inventoryRows,
    onSelect: (item) => {
      const slotIndex = getSelectedHotbarIndex();
      const category = item?.category ?? null;
      if (category == null) {
        console.error("[hotbar] missing category on item", item);
        return;
      }
      setHotbarItem(slotIndex, item);
    },
    onClose: () => {
      setInventoryOpen(false);
    },
    onEscape: () => {
      canvas.focus();
      setInventoryOpen(false);
    },
    onToggle: () => {
      setInventoryOpen(!isInventoryOpen());
    },
    canToggle: () => getGameMode() === "creative" && !chat.isOpen(),
  });
  setInventoryOpen = (open, forceRender = false) => {
    const next = open === true;
    if (isInventoryOpen() === next && !forceRender) {
      return;
    }
    const snapshot = typeof window.mcSetPlayerInventoryOpen === "function"
      ? window.mcSetPlayerInventoryOpen(next)
      : null;
    const openState = snapshot?.inventory_open ?? next;
    window.mcInventoryOpen = openState;
    inventory.setOpen(openState);
    if (openState) {
      if (document.pointerLockElement) document.exitPointerLock();
      crosshair.style.display = "none";
    } else if (!chat.isOpen()) {
      crosshair.style.display = "block";
      canvas.focus();
      canvas.requestPointerLock();
    }
  };

  const initialInventory = getInventorySnapshot();
  syncInventorySnapshot = (snapshot) => {
    const next = snapshot ?? initialInventory;
    const items = padItems(next?.hotbar_slots ?? [], hotbarSlotCount);
    const changed = items.some((item, index) => {
      const current = hotbarViewItems[index];
      return item?.name !== current?.name || item?.category !== current?.category;
    });
    if (changed) {
      setHotbarItems(items, false);
    }
    const selected = clampHotbarIndex(next?.selected_hotbar_index ?? 0);
    if (typeof hotbar.select === "function") {
      hotbar.select(selected);
    }
    const open = next?.inventory_open === true;
    window.mcInventoryOpen = open;
    inventory.setOpen(open);
    crosshair.style.display = open || chat.isOpen() ? "none" : "block";
  };
  syncInventorySnapshot(initialInventory);
  setInventoryOpen(initialInventory?.inventory_open === true, true);
  const pauseMenu = createPauseMenu({
    parent: document.body,
    designer,
    onOpen: () => {
      player.applyIntent(false);
      if (document.pointerLockElement === canvas) document.exitPointerLock();
      crosshair.style.display = "none";
    },
    onResume: () => {
      if (isInventoryOpen() || chat.isOpen()) return;
      crosshair.style.display = "block";
      canvas.focus();
      canvas.requestPointerLock();
    },
    onSaveAndQuit: () => {
      if (designer) {
        return onSaveAndQuit();
      }
      const encodeSave = window.mcEncodeGameSave;
      if (typeof encodeSave !== "function") {
        throw new Error("MoonBit game save encoder is unavailable");
      }
      player.applyIntent(false);
      return onSaveAndQuit(encodeSave(Date.now()));
    },
  });
  const markEditedVoxelSections = (wx, wy, wz, keys) => {
    if (!Array.isArray(keys) || keys.length === 0) return;
    if (typeof window.mcMarkChunkBlockChanged === "function") {
      window.mcMarkChunkBlockChanged(wx, wy, wz);
    }
  };

  const drawCamera = {
    position: [0, 0, 0],
    direction: [0, 0, 0],
    center: [0, 0, 0],
  };
  const raycastCamera = {
    position: [0, 0, 0],
    direction: [0, 0, 0],
    center: [0, 0, 0],
  };
  const projMatrix = new Float32Array(16);
  const viewMatrix = new Float32Array(16);
  const mvpMatrix = new Float32Array(16);
  let biomeHudFrame = 0;
  let biomeHudCached = "Unknown";

  const setBlock = (wx, wy, wz, id) => {
    const keys = setBlockIdAt(wx, wy, wz, id);
    if (!Array.isArray(keys) || keys.length === 0) return false;
    markEditedVoxelSections(wx, wy, wz, keys);
    return true;
  };

  const raycastBlocks = (origin, dir, maxDist = 10, step = 0.05, includeLiquidHit = false) => {
    const res = window.mcRaycastBlocks(
      origin,
      dir,
      maxDist,
      airLongId,
      includeLiquidHit,
    );
    if (!res) return null;
    const block = res.block;
    const prev = res.prev == null ? null : res.prev;
    const click = res.click == null ? { _0: 0.5, _1: 0.5, _2: 0.5 } : res.click;
    return { block, prev, click };
  };

  const updateOutline = (camera) => {
    const hit = raycastBlocks(camera.position, camera.direction);
    if (!hit) return null;
    const currentId = getBlockId(hit.block[0], hit.block[1], hit.block[2]);
    if (!Number.isFinite(currentId)) return null;
    if (currentId === airLongId) return null;
    const renderBlock = typeof window.mcGetRenderBlockByInternalId === "function"
      ? window.mcGetRenderBlockByInternalId(blockRegistry, currentId)
      : null;
    const block = renderBlock && renderBlock.block ? renderBlock.block : null;
    const isSelectable = block
      ? block.selectable
      : currentId !== airLongId;
    if (!isSelectable) return null;
    return { pos: hit.block, internalId: currentId };
  };

  const onMouseDown = (event) => {
    if (document.pointerLockElement !== canvas) return;
    event.preventDefault();
    cameraFromYawPitch(
      raycastCamera,
      player.state.position[0],
      player.state.position[1] + 1.65,
      player.state.position[2],
      player.state.yaw,
      player.state.pitch,
    );
    if (event.button === 0) {
      const hit = raycastBlocks(raycastCamera.position, raycastCamera.direction);
      if (!hit) return;
      const slotIndex = getSelectedHotbarIndex();
      const selectedItem = hotbarViewItems[slotIndex];
      const category = selectedItem?.category ?? "none";
      if (selectedItem && selectedItem.category == null) {
        console.error("[hotbar] missing category on item", selectedItem);
        return;
      }
      const useItem = window.mcUseItem;
      const applyUse = window.mcApplyUseAction;
      if (typeof useItem === "function" && typeof applyUse === "function") {
        const action = useItem(selectedItem?.name ?? "", category, hit.block);
        const keys = applyUse(action);
        if (Array.isArray(keys)) {
          markEditedVoxelSections(hit.block[0], hit.block[1], hit.block[2], keys);
        }
      }
    } else if (event.button === 2) {
      const slotIndex = getSelectedHotbarIndex();
      const selectedItem = hotbarViewItems[slotIndex];
      if (!selectedItem) {
        const emptyHit = raycastBlocks(raycastCamera.position, raycastCamera.direction, 10, 0.05, false);
        if (emptyHit && typeof window.mcRequestZombieNavigation === "function") {
          window.mcRequestZombieNavigation(
            emptyHit.block[0], emptyHit.block[1], emptyHit.block[2],
          );
        }
        return;
      }
      const category = selectedItem.category;
      if (category == null) {
        console.error("[hotbar] missing category on item", selectedItem);
        return;
      }
      if (category !== "item" && category !== "block") return;
      const includesLiquid = window.mcItemIncludesLiquid;
      const includeLiquidHit = typeof includesLiquid === "function" &&
        includesLiquid(selectedItem.name, category) === true;
      const hit = raycastBlocks(
        raycastCamera.position,
        raycastCamera.direction,
        10,
        0.05,
        includeLiquidHit,
      );
      if (!hit || !hit.prev) return;
      const useItemOn = window.mcUseItemOn;
      const applyUseOn = window.mcApplyUseOnAction;
      if (typeof useItemOn === "function" && typeof applyUseOn === "function") {
        const action = useItemOn(selectedItem.name, category, hit.block, hit.prev, hit.click);
        const keys = applyUseOn(
          action,
          player.state.position,
          player.state.entityHeight ?? 0,
          player.state.entityRadius ?? 0,
        );
        if (Array.isArray(keys)) {
          // Slabs may merge into the hit cell instead of occupying the adjacent cell.
          markEditedVoxelSections(hit.block[0], hit.block[1], hit.block[2], keys);
          markEditedVoxelSections(hit.prev[0], hit.prev[1], hit.prev[2], keys);
        }
      }
    }
  };

  const onContextMenu = (event) => event.preventDefault();
  const onHotbarSelect = (event) => {
    selectHotbarIndex(event.detail?.index ?? 0);
  };
  canvas.addEventListener("contextmenu", onContextMenu);
  canvas.addEventListener("mousedown", onMouseDown);
  if (hotbar?.host) {
    hotbar.host.addEventListener("hotbarselect", onHotbarSelect);
  }

  const visibility = createVisibleMeshes();
  const { visibleMeshes, normalMeshes, leafMeshes, transparentDraws } = visibility;
  let animationFrame = null;
  let disposed = false;

  let worldUniforms, leafUniforms, waterUniforms;
  function drawTransparentMeshes() {
    transparentDraws.sort((a, b) => b.distanceSquared - a.distanceSquared);
    for (const entry of transparentDraws) {
      if (entry.draw) { entry.draw(); continue; }
      const isWater = entry.kind === "water";
      drawMeshPart(gpu, isWater ? "water" : "world", entry.mesh,
        isWater ? waterUniforms : worldUniforms, blockAtlas, biomeTints.waterTexture, true);
    }
  }

  function drawOutline(outlineBlock, camera) {
    if (!outlineBlock) return;
    const boxes = getBlockOutlineDesc(outlineBlock.internalId)?.boxes;
    const offset = outlineBlock.pos.map((value, index) => value - camera.direction[index] * 0.006);
    for (const box of Array.isArray(boxes) ? boxes : []) {
      const outline = getOutlineBuffer(box);
      gpu.draw("outline", [outline.buffer], outline.count, { mvp: mvpMatrix, offset, color: [0, 0, 0, 1] });
    }
  }

  function updateDebugHud(renderDistance) {
    const cx = Math.floor(player.state.position[0] / size);
    const cz = Math.floor(player.state.position[2] / size);
    if ((biomeHudFrame & 7) === 0) {
      biomeHudCached = typeof window.mcGetBiomeName === "function"
        ? window.mcGetBiomeName(
          Math.floor(player.state.position[0]),
          Math.floor(player.state.position[2]),
        )
        : "Unknown";
    }
    biomeHudFrame += 1;
    debugHud.textContent =
      `X: ${player.state.position[0].toFixed(0)} ` +
      `Y: ${player.state.position[1].toFixed(0)} ` +
      `Z: ${player.state.position[2].toFixed(0)} ` +
      `| C: ${cx},${cz} ` +
      `| Biome: ${biomeHudCached} ` +
      `| RD: ${renderDistance} ` +
      `| Chunks: ${chunkMeshes.size} ` +
      `| Visible: ${visibleMeshes.length} ${UPDATE_LABEL}\nBuild with MoonBit`;
  }

  function draw() {
    if (disposed) return;
    const canvasSize = resizeCanvas(gpu, canvas);

    const now = performance.now();
    const delta = Math.min(0.05, (now - lastFrameTime) / 1000);
    lastFrameTime = now;
    if (!pauseMenu.isOpen()) {
      tickGame(delta, !isInventoryOpen() && !chat.isOpen());
      window.mcUpdateGltfRenderer(gltfEntityRenderer, delta);
      if (typeof window.mcTickEntityRuntime === "function") {
        window.mcTickEntityRuntime(gltfEntityRenderer, delta);
      }
    }

    const eyeHeight = 1.65;
    const camera = cameraFromYawPitch(
      drawCamera,
      player.state.position[0],
      player.state.position[1] + eyeHeight,
      player.state.position[2],
      player.state.yaw,
      player.state.pitch,
    );
    const isWaterAt = window.mcIsWaterAt;
    const cameraUnderwater = typeof isWaterAt === "function" &&
      isWaterAt(
        Math.floor(camera.position[0]),
        Math.floor(camera.position[1]),
        Math.floor(camera.position[2]),
      ) === true;
    const outlineBlock = updateOutline(camera);
    const aspect = canvasSize.width / canvasSize.height;
    const fov = (window.mcFov ?? 60) * (Math.PI / 180);
    const renderDistance = getRenderDistance();
    const activeFogColor = cameraUnderwater
      ? skyUnderwaterHorizonColor
      : skyHorizonColor;
    gpu.begin([...skyVoidColor, 1]);
    drawSky(camera, fov, aspect, cameraUnderwater);
    const fogFar = cameraUnderwater
      ? Math.max(8, size * 1.65)
      : (renderDistance + 0.6) * size;
    const fogNear = cameraUnderwater ? fogFar * 0.18 : fogFar * 0.55;
    // Fully fogged geometry must remain inside the camera's far plane.
    const farClip = fogFar + meshSectionSize * Math.sqrt(3);
    mat4Perspective(projMatrix, fov, aspect, 0.1, farClip);
    mat4LookAt(viewMatrix, camera.position, camera.center, UP_VECTOR);
    mat4Mul(mvpMatrix, projMatrix, viewMatrix);
    const leafTint = window.mcOakLeavesDefaultTint;
    worldUniforms = {
      mvp: mvpMatrix, camera: camera.position, fog: activeFogColor,
      params: [fogNear, fogFar, window.mcDebugSolid ? 1 : 0, cameraUnderwater ? 1 : 0],
      grid: [biomeTintState.originX, biomeTintState.originZ, 1 / biomeTintState.width, 1 / biomeTintState.height],
    };
    leafUniforms = { ...worldUniforms, tint: [...leafTint.slice(0, 3), biomeTints.leafTexture && biomeTintState.valid ? biomeTintState.step : 0] };
    waterUniforms = { ...worldUniforms, tint: [0, 0, 0, biomeTints.waterTexture && biomeTintState.valid ? biomeTintState.step : 0] };
    visibility.collect(chunkMeshes, camera, fov, renderDistance, size, meshSectionSize);
    for (const part of normalMeshes) drawMeshPart(gpu, "world", part, worldUniforms, blockAtlas);
    for (const part of leafMeshes) drawMeshPart(gpu, "leaf", part, leafUniforms, blockAtlas, biomeTints.leafTexture);
    window.mcRenderGltfRenderer(
      gltfEntityRenderer,
      viewMatrix,
      mvpMatrix,
      camera.position,
      activeFogColor,
      fogNear,
      fogFar,
      (distanceSquared, draw) => transparentDraws.push({ distanceSquared, draw }),
    );

    drawTransparentMeshes();

    drawOutline(outlineBlock, camera);

    gpu.end();
    updateDebugHud(renderDistance);
    animationFrame = requestAnimationFrame(drawSafely);
  }

  function drawSafely() {
    try { draw(); } catch (error) {
      debugHud.textContent = error.message;
      console.error(error);
    }
  }
  drawSafely();
  return {
    dispose: () => {
      if (disposed) return;
      disposed = true;
      if (animationFrame !== null) cancelAnimationFrame(animationFrame);
      if (document.pointerLockElement === canvas) document.exitPointerLock();
      canvas.removeEventListener("contextmenu", onContextMenu);
      canvas.removeEventListener("mousedown", onMouseDown);
      if (hotbar?.host) hotbar.host.removeEventListener("hotbarselect", onHotbarSelect);
      player.dispose();
      hotbar.dispose();
      inventory.dispose();
      chat.dispose();
      pauseMenu.dispose();
      meshStore.dispose();
      for (const outline of outlineCache.values()) {
        gpu.release(outline.buffer);
      }
      outlineCache.clear();
      gpu.release(blockAtlas);
      biomeTints.dispose();
      gpu.dispose();
      delete window.mcGltfEntityApi;
      window.mcInventoryOpen = false;
      debugHud.remove();
      crosshair.remove();
      canvas.remove();
    },
  };
}

export {
  renderTestChunk,
};
