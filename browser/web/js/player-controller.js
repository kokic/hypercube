// Browser input adapter for the MoonBit-owned player runtime.

function createPlayerController({
  canvas,
  canControl,
  sensitivity = 0.0014,
}) {
  const setMoveIntent = window.mcSetPlayerMoveIntent;
  const addLookIntent = window.mcAddPlayerLookIntent;
  const stopMining = window.mcStopMining;
  const cancelSecondary = window.mcCancelSecondary;
  const releaseSecondary = window.mcReleaseSecondary;
  if (typeof setMoveIntent !== "function" ||
    typeof addLookIntent !== "function" ||
    typeof stopMining !== "function" ||
    typeof cancelSecondary !== "function" ||
    typeof releaseSecondary !== "function") {
    throw new Error("MoonBit player runtime is unavailable");
  }

  const state = {
    position: [0, 0, 0],
    yaw: 0,
    pitch: 0,
  };
  const keys = new Set();
  let isRun = false;
  let lastWUpTime = -Infinity;
  let lastSpaceUpTime = -Infinity;

  const syncSnapshot = (snapshot) => {
    const position = Array.from(snapshot?.position ?? []).map(Number);
    if (position.length < 3 || !position.slice(0, 3).every(Number.isFinite)) {
      throw new Error("MoonBit player snapshot has an invalid position");
    }
    const yaw = Number(snapshot?.yaw);
    const pitch = Number(snapshot?.pitch);
    if (!Number.isFinite(yaw) || !Number.isFinite(pitch)) {
      throw new Error("MoonBit player snapshot has an invalid orientation");
    }
    state.position[0] = position[0];
    state.position[1] = position[1];
    state.position[2] = position[2];
    state.yaw = yaw;
    state.pitch = pitch;
    return state;
  };

  const onKey = (event, isDown) => {
    const key = event.code;
    if (!isDown) {
      if (!keys.delete(key)) return;
      if (key === "KeyW") {
        isRun = false;
        lastWUpTime = performance.now();
      }
      if (key === "Space") lastSpaceUpTime = performance.now();
      return;
    }
    if (document.pointerLockElement !== canvas || !canControl() || event.repeat || keys.has(key)) return;
    keys.add(key);
    if (key === "KeyW") isRun = performance.now() - lastWUpTime < 300;
    if (key === "Space" && performance.now() - lastSpaceUpTime < 300 &&
      typeof window.mcTogglePlayerFlight === "function") {
      window.mcTogglePlayerFlight();
    }
    if (key === "KeyQ" && !event.ctrlKey && !event.metaKey && !event.altKey &&
      !event.shiftKey && !event.isComposing && !event.defaultPrevented) {
      window.mcDropSelected();
    }
  };

  const onMouseMove = (event) => {
    if (document.pointerLockElement !== canvas || !canControl()) return;
    addLookIntent(
      event.movementX * sensitivity,
      -event.movementY * sensitivity,
    );
  };

  const onMouseUp = (event) => {
    if (event.button === 0) stopMining();
    if (event.button !== 2) return;
    if (document.pointerLockElement !== canvas || !canControl() ||
      document.hidden || !document.hasFocus()) {
      cancelSecondary();
      return;
    }
    // A changed crouch key can move the eye before the next physics tick.
    applyIntent();
    releaseSecondary();
  };

  const onClick = () => {
    if (canControl()) canvas.requestPointerLock();
  };

  const applyIntent = (active = true) => {
    if (!active) {
      stopMining();
      cancelSecondary();
      keys.clear();
      isRun = false;
      lastWUpTime = -Infinity;
      lastSpaceUpTime = -Infinity;
    }
    setMoveIntent({
      forward: keys.has("KeyW"),
      back: keys.has("KeyS"),
      left: keys.has("KeyA"),
      right: keys.has("KeyD"),
      up: keys.has("Space"),
      down: keys.has("ShiftLeft") || keys.has("ShiftRight"),
      sprint: isRun,
      fast: keys.has("ControlLeft") || keys.has("ControlRight"),
    });
  };

  // Protect the open world from reload even when a menu or chat owns focus.
  const onPerspectiveKey = (event) => {
    if (event.code !== "F5") return;
    event.preventDefault();
    event.stopPropagation();
    if (!event.repeat && document.pointerLockElement === canvas && canControl()) {
      window.mcTogglePerspective();
    }
  };
  const onKeyDown = (event) => onKey(event, true);
  const onKeyUp = (event) => onKey(event, false);
  const releaseInput = () => applyIntent(false);
  const onPointerLockChange = () => {
    if (document.pointerLockElement !== canvas) releaseInput();
    // A lock requested before the menu appeared may complete afterwards.
    else if (!canControl()) document.exitPointerLock();
  };
  const onVisibilityChange = () => {
    if (document.hidden) releaseInput();
  };
  window.addEventListener("keydown", onPerspectiveKey, { capture: true });
  window.addEventListener("keydown", onKeyDown);
  window.addEventListener("keyup", onKeyUp);
  window.addEventListener("mouseup", onMouseUp);
  window.addEventListener("blur", releaseInput);
  document.addEventListener("pointerlockchange", onPointerLockChange);
  document.addEventListener("visibilitychange", onVisibilityChange);
  document.addEventListener("mousemove", onMouseMove);
  canvas.addEventListener("click", onClick);

  const sync = (snapshot) => syncSnapshot(snapshot);

  const dispose = () => {
    window.removeEventListener("keydown", onPerspectiveKey, { capture: true });
    window.removeEventListener("keydown", onKeyDown);
    window.removeEventListener("keyup", onKeyUp);
    window.removeEventListener("mouseup", onMouseUp);
    window.removeEventListener("blur", releaseInput);
    document.removeEventListener("pointerlockchange", onPointerLockChange);
    document.removeEventListener("visibilitychange", onVisibilityChange);
    document.removeEventListener("mousemove", onMouseMove);
    canvas.removeEventListener("click", onClick);
    releaseInput();
  };

  return { state, applyIntent, sync, dispose };
}

export {
  createPlayerController,
};
