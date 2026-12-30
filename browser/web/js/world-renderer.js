import { createChunkMeshes } from "./chunk-meshes.js";
import { sampleAtmosphere } from "./atmosphere.js";
import { createBiomeTints } from "./biome-tints.js";
import { createVisibleMeshes } from "./visible-meshes.js";
import { getShaderSource } from "../cubical/shader/shader.js";
import { createGpuRenderer } from "../cubical/webgpu/renderer.js";
import { initializeItemIcons } from "./item-icons.js";
import {
  createPlayerController,
} from "./player-controller.js";
import { createHotbarUI, HOTBAR_CLEARANCE } from "./hotbar-ui.js";
import { createInventoryUI } from "./inventory-ui.js";
import { createChatUI } from "./chat-ui.js";
import { createBlueprintFs } from "./blueprint-fs.js";
import { createPauseMenu } from "./pause-menu.js";
import { createSoundEffects } from "./sound-effects.js";
import { createBlockAtlasTexture, createBlockBuffers } from "./block-textures.js";
import { createFirstPersonRenderer } from "./first-person.js";
import {
  mcMat4Perspective as mat4Perspective,
  mcMat4LookAt as mat4LookAt,
  mcMat4Mul as mat4Mul,
} from "../cubical/camera/camera.js";

const DEFAULT_MESH_SECTION_SIZE = 8;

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

function createCanvas() {
  const canvas = document.createElement("canvas");
  canvas.tabIndex = 0;
  // Use the same viewport as the fixed crosshair, outside inline layout and scrolling.
  canvas.style.position = "fixed";
  canvas.style.inset = "0";
  canvas.style.width = "100%";
  canvas.style.height = "100%";
  document.body.appendChild(canvas);
  return canvas;
}

function resizeCanvas(gpu, canvas) {
  const dpr = window.devicePixelRatio || 1;
  const limit = gpu.device.limits.maxTextureDimension2D;
  const width = Math.max(1, Math.min(limit, Math.floor(canvas.clientWidth * dpr)));
  const height = Math.max(1, Math.min(limit, Math.floor(canvas.clientHeight * dpr)));
  if (canvas.width !== width) canvas.width = width;
  if (canvas.height !== height) canvas.height = height;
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
  const { mcUpVector: UP_VECTOR, mcUpdateLabel: UPDATE_LABEL } = window;
  const canvas = createCanvas();
  let gpu;
  try {
    gpu = await createGpuRenderer(canvas, getShaderSource, ["world", "leaf", "water", "crack", "outline", "sky", "gltf", "particle"]);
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
  const meshStore = createChunkMeshes(gpu, textures);
  const chunkMeshes = meshStore.meshes;
  const meshSectionRaw = Number(window.mcChunkSectionSize ?? DEFAULT_MESH_SECTION_SIZE);
  const meshSectionSize = Number.isFinite(meshSectionRaw)
    ? Math.max(1, Math.floor(meshSectionRaw))
    : DEFAULT_MESH_SECTION_SIZE;
  const blockAtlas = createBlockAtlasTexture(gpu, textures);
  const worldItemBuffers = new WeakMap();
  const sampleLight = (x, y, z) => window.mcSampleWorldLight(x, y, z, currentGameFrame.sunlight.intensity);
  const scene = window.mcCreateGltfRenderer(
    gpu,
    Array.isArray(window.mcGltfEntities) ? window.mcGltfEntities : [],
    sampleLight,
  );
  const firstPerson = createFirstPersonRenderer(gpu, scene, textures, blockAtlas);
  const gltfEntityRenderer = scene.entities;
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
  const biomeTints = createBiomeTints(gpu, textures);
  const biomeTintState = biomeTints.state;

  let currentGameFrame = null;
  const canUseItems = () => currentGameFrame !== null && !currentGameFrame.player.dead &&
    !pauseMenu.isOpen() && !chat.isOpen();
  const canControl = () => canUseItems() && !isInventoryOpen();
  const player = createPlayerController({ canvas, canControl });
  let lastFrameTime = performance.now();
  const getInventorySnapshot = () => currentGameFrame.inventory;
  const getRenderDistance = () => {
    const value = Number(currentGameFrame?.render_distance);
    return Number.isInteger(value) && value >= 0
      ? value
      : (window.mcRenderDistance ?? 2);
  };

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

  const applyGameFrame = (frame) => {
    if (!frame?.chunk || !frame?.player || !frame?.inventory) {
      throw new Error("MoonBit game runtime emitted an invalid frame");
    }
    const previous = currentGameFrame?.inventory;
    const deathChanged = currentGameFrame?.player.dead !== frame.player.dead;
    currentGameFrame = frame;
    renderPlayer();
    renderInventory(previous, deathChanged);
    if (frame.interaction_hint) {
      const label = frame.inventory.inventory_open && frame.inventory.game_mode === "creative" ? inventory : hotbar;
      label.showLabel(frame.interaction_hint);
    }
    if (deathChanged) pauseMenu.sync();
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
    applyGameFrame(tick(blockRegistry, delta, sound.play));
  };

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

  function renderPlayer() {
    player.sync(currentGameFrame.player);
    hotbar.syncVitals(currentGameFrame.player);
  }

  function syncControls() {
    const active = canControl();
    crosshair.style.display = active ? "block" : "none";
    if (!active) {
      sound.stop();
      player.applyIntent(false);
      if (document.pointerLockElement === canvas) document.exitPointerLock();
    } else if (document.hasFocus()) {
      canvas.focus();
      canvas.requestPointerLock();
    }
  }

  function syncMenu() {
    pauseMenu.sync();
    syncControls();
  }

  const isInventoryOpen = () => getInventorySnapshot().inventory_open;
  const chat = createChatUI({
    parent: document.body,
    bottom: HOTBAR_CLEARANCE,
    canOpen: () => !pauseMenu.isOpen() && !isInventoryOpen(),
    onOpen: syncMenu,
    onClose: syncMenu,
    onComplete: window.mcCompleteCommand,
    onSubmit: (text) => {
      if (!text.trimStart().startsWith("/")) return null;
      const handled = blueprintFs.handleCommand(text);
      if (handled) return handled;
      const executeCommand = window.mcExecuteCommand;
      const result = executeCommand(text);
      // Chat closes before the next tick, including after /kill and /respawn.
      currentGameFrame.player = window.mcPlayerSnapshot();
      renderPlayer();
      syncInventorySnapshot(window.mcPlayerInventorySnapshot());
      return {
        success: result?.success === true,
        message: typeof result?.message === "string"
          ? result.message
          : "Command did not return a result",
      };
    },
  });
  const blueprintFs = createBlueprintFs();
  const selectHotbarIndex = (index) => {
    if (index !== getInventorySnapshot().selected_hotbar_index) {
      syncInventorySnapshot(window.mcSelectPlayerHotbar(index));
    }
  };

  const hotbarSize = window.mcHotbarSlotCount;
  const hotbar = createHotbarUI({
    canvas,
    textures,
    slotCount: hotbarSize,
    getInventorySnapshot,
    onSelect: selectHotbarIndex,
    canSelect: canUseItems,
  });
  hotbar.loadImages().catch((err) => {
    console.error("hotbar load failed", err);
  });

  const creativeItems = window.mcCollectInventoryItems();
  reportMissingTextures(creativeItems, "inventory");
  const inventory = createInventoryUI({
    textures,
    creativeItems,
    columns: window.mcInventoryGridX,
    hotbarSize,
    getInventorySnapshot,
    onSelectHotbar: selectHotbarIndex,
    interactStorage: (index, action) => syncInventorySnapshot(window.mcInteractPlayerStorage(index, action)),
    swapStorage: designer ? null : (index, hotbar) => syncInventorySnapshot(window.mcSwapPlayerStorage(index, hotbar)),
    interactContainer: (index, action) => syncInventorySnapshot(window.mcInteractContainer(index, action)),
    getCraftRecipes: window.mcPlayerCraftRecipes,
    onCraft: (name, maximum) => syncInventorySnapshot(window.mcCraftPlayerItem(name, maximum)),
    onPickItem: (item) => syncPick(window.mcPickCreativeItem(item.name, item.category)),
    onToggle: () => syncInventorySnapshot(window.mcSetPlayerInventoryOpen(!isInventoryOpen())),
    canUseItems,
  });

  function syncPick(snapshot) {
    if (snapshot) syncInventorySnapshot(snapshot);
  }

  function syncInventorySnapshot(snapshot) {
    const previous = getInventorySnapshot();
    currentGameFrame.inventory = snapshot;
    renderInventory(previous);
  }

  function renderInventory(previous, deathChanged = false) {
    const snapshot = getInventorySnapshot();
    hotbar.sync(previous);
    inventory.sync(previous);
    if (deathChanged || previous?.inventory_open !== snapshot.inventory_open) syncControls();
  }

  const sound = createSoundEffects(canvas, canControl);
  const pauseMenu = createPauseMenu({
    parent: document.body,
    designer,
    sound,
    getPlayer: () => currentGameFrame.player,
    isChatOpen: chat.isOpen,
    onToggle: syncControls,
    onRespawn: () => {
      currentGameFrame.player = window.mcRespawnPlayer();
      renderPlayer();
      syncMenu();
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
      const payload = encodeSave(Date.now());
      if (payload == null) {
        return "The skiff is blocked. Resume play and get to safety before saving.";
      }
      return onSaveAndQuit(payload);
    },
  });
  const projMatrix = new Float32Array(16);
  const viewMatrix = new Float32Array(16);
  const mvpMatrix = new Float32Array(16);
  let biomeHudFrame = 0;
  let biomeHudCached = "Unknown";

  const onMouseDown = (event) => {
    if (!canControl() || document.pointerLockElement !== canvas) return;
    event.preventDefault();
    if (event.button === 1) {
      syncPick(window.mcPickBlock());
      return;
    }
    if (event.button === 0 || event.button === 2) {
      // A modifier may have changed since the last movement tick.
      player.applyIntent();
      syncInventorySnapshot(window.mcInteract(event.button === 2, sound.play));
    }
  };

  const onContextMenu = (event) => event.preventDefault();
  canvas.addEventListener("contextmenu", onContextMenu);
  canvas.addEventListener("mousedown", onMouseDown);

  const visibility = createVisibleMeshes();
  const { visibleMeshes, normalMeshes, leafMeshes, transparentDraws } = visibility;
  let animationFrame = null;
  let disposed = false;

  let worldUniforms, leafUniforms, waterUniforms;
  function drawWorldItem({ mesh, shader, blend }, model, light, distanceSquared) {
    if (!worldItemBuffers.has(mesh)) worldItemBuffers.set(mesh, createBlockBuffers(gpu, textures, mesh));
    const uniforms = shader === "leaf" ? leafUniforms : shader === "water" ? waterUniforms : worldUniforms;
    const tint = shader === "leaf" ? biomeTints.leafTexture : shader === "water" ? biomeTints.waterTexture : undefined;
    const draw = () => gpu.draw(shader, worldItemBuffers.get(mesh), mesh.count, {
      ...uniforms, model, sun: [0, 0, 0, light],
    }, blockAtlas, tint, { blend });
    if (blend) transparentDraws.push({ distanceSquared, draw });
    else draw();
  }

  function drawTransparentMeshes() {
    transparentDraws.sort((a, b) => b.distanceSquared - a.distanceSquared);
    for (const entry of transparentDraws) {
      if (entry.draw) { entry.draw(); continue; }
      const isWater = entry.kind === "water";
      drawMeshPart(gpu, isWater ? "water" : "world", entry.mesh,
        isWater ? waterUniforms : worldUniforms, blockAtlas, biomeTints.waterTexture, true);
    }
  }

  let crackMesh = null;
  function drawMining(mining) {
    const surface = mining?.surface;
    if (crackMesh && crackMesh.surface !== surface) {
      gpu.releaseMesh(crackMesh);
      crackMesh = null;
    }
    if (!surface || !surface.mesh.count) return;
    if (!crackMesh) {
      const buffers = createBlockBuffers(gpu, textures, surface.mesh);
      // Keep local face UVs alongside the atlas UVs used for the block cutout.
      buffers.push(gpu.buffer(window.mcMeshFloats(surface.mesh.uvs)));
      crackMesh = { surface, buffers };
    }
    const rect = textures.rectByIndex[textures.textureIndex.get(mining.texture)];
    gpu.draw("crack", crackMesh.buffers, surface.mesh.count, {
      ...worldUniforms, grid: [rect.u0, rect.v0, rect.u1, rect.v1],
      material: [surface.tinted ? 1 : 0],
    }, blockAtlas);
  }

  function drawOutline(outlineBlock, camera) {
    if (!outlineBlock) return;
    const boxes = window.mcGetBlockOutlineDesc(outlineBlock.internalId, ...outlineBlock.pos)?.boxes;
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
    const paused = pauseMenu.isOpen();
    if (!paused) {
      tickGame(delta, canControl());
      window.mcUpdateGltfRenderer(gltfEntityRenderer, delta);
      if (typeof window.mcTickEntityRuntime === "function") {
        window.mcTickEntityRuntime(gltfEntityRenderer, delta);
      }
    }

    const aspect = canvasSize.width / canvasSize.height;
    const fov = (window.mcFov ?? 60) * (Math.PI / 180);
    const nearClip = 0.1;
    const halfHeight = nearClip * Math.tan(fov / 2);
    // Enclose all four near-plane corners as the camera rotates.
    const clearance = Math.hypot(nearClip, halfHeight, halfHeight * aspect);
    const view = window.mcPlayerView(paused ? 0 : delta, clearance);
    const camera = view.camera;
    const cameraUnderwater = view.underwater;
    const outlineBlock = view.outline;
    const renderDistance = getRenderDistance();
    const { sunlight, overcast } = currentGameFrame;
    const atmosphere = sampleAtmosphere(sunlight, cameraUnderwater, overcast);
    const activeFogColor = atmosphere.horizon;
    const fogFar = cameraUnderwater
      ? Math.max(8, size * 1.65)
      : (renderDistance + 0.6) * size;
    const fogNear = cameraUnderwater ? fogFar * 0.18 : fogFar * 0.55;
    // Fully fogged geometry must remain inside the camera's far plane.
    const farClip = fogFar + meshSectionSize * Math.sqrt(3);
    mat4Perspective(projMatrix, fov, aspect, nearClip, farClip);
    mat4LookAt(viewMatrix, camera.position, camera.center, UP_VECTOR);
    mat4Mul(mvpMatrix, projMatrix, viewMatrix);
    gpu.begin(undefined, firstPerson(paused ? 0 : delta, aspect));
    gpu.draw("sky", [], 3, {
      ...atmosphere, view: viewMatrix,
      params: [1 / projMatrix[0], 1 / projMatrix[5], sunlight.daylight],
    });
    const leafTint = window.mcOakLeavesDefaultTint;
    worldUniforms = {
      mvp: mvpMatrix, camera: camera.position, fog: activeFogColor, sun: atmosphere.sun,
      params: [fogNear, fogFar, window.mcDebugSolid ? 1 : 0, cameraUnderwater ? 1 : 0],
      grid: [biomeTintState.originX, biomeTintState.originZ, 1 / biomeTintState.width, 1 / biomeTintState.height],
    };
    leafUniforms = { ...worldUniforms, tint: [...leafTint.slice(0, 3), biomeTints.leafTexture && biomeTintState.valid ? biomeTintState.step : 0] };
    waterUniforms = { ...worldUniforms, tint: [0, 0, 0, biomeTints.waterTexture && biomeTintState.valid ? biomeTintState.step : 0] };
    visibility.collect(chunkMeshes, camera, fov, renderDistance, size, meshSectionSize);
    for (const part of normalMeshes) drawMeshPart(gpu, "world", part, worldUniforms, blockAtlas);
    for (const part of leafMeshes) drawMeshPart(gpu, "leaf", part, leafUniforms, blockAtlas, biomeTints.leafTexture);
    drawMining(view.mining);
    window.mcRenderDroppedItems(camera, fogFar, sampleLight, drawWorldItem);
    window.mcRenderGltfRenderer(
      scene,
      view.showLocalPlayer,
      viewMatrix,
      mvpMatrix,
      camera.position,
      activeFogColor,
      fogNear,
      fogFar,
      (distanceSquared, draw) => transparentDraws.push({ distanceSquared, draw }),
      drawWorldItem,
    );

    gpu.drawParticles(window.mcParticleFrame(paused ? 0 : delta), worldUniforms, viewMatrix);
    gpu.drawParticles(currentGameFrame.precipitation, worldUniforms, viewMatrix, { rain: true });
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
      sound.dispose();
      player.dispose();
      hotbar.dispose();
      inventory.dispose();
      chat.dispose();
      pauseMenu.dispose();
      window.mcClearParticles();
      meshStore.dispose();
      if (crackMesh) gpu.releaseMesh(crackMesh);
      for (const outline of outlineCache.values()) {
        gpu.release(outline.buffer);
      }
      outlineCache.clear();
      gpu.release(blockAtlas);
      biomeTints.dispose();
      gpu.dispose();
      delete window.mcGltfEntityApi;
      delete window.mcEncodeGameSave;
      debugHud.remove();
      crosshair.remove();
      canvas.remove();
    },
  };
}

export {
  renderTestChunk,
};
