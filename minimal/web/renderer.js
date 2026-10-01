import { getShaderSource, cameraMatrix } from "./runtime.js";
import { createGpuRenderer } from "./gpu.js";

export async function createRenderer(canvas) {
  const gpu = await createGpuRenderer(canvas, getShaderSource, ["solid"]);
  const meshes = new Map();
  const events = new AbortController();
  let yaw = 0.65;
  let pitch = 0.55;
  let distance = 32;
  let pointer = null;
  let frame = 0;
  let disposed = false;

  function release(mesh) {
    for (const buffer of mesh.buffers) gpu.release(buffer);
  }

  function draw() {
    frame = 0;
    if (disposed) return;
    const scale = Math.min(window.devicePixelRatio || 1, 2);
    const limit = gpu.device.limits.maxTextureDimension2D;
    const width = Math.max(1, Math.min(limit, Math.round(canvas.clientWidth * scale)));
    const height = Math.max(1, Math.min(limit, Math.round(canvas.clientHeight * scale)));
    if (canvas.width !== width || canvas.height !== height) {
      canvas.width = width;
      canvas.height = height;
    }
    gpu.begin([0.09, 0.13, 0.17, 1]);
    const radius = distance * Math.cos(pitch);
    const eye = [radius * Math.sin(yaw), 1 + distance * Math.sin(pitch), radius * Math.cos(yaw)];
    const mvp = cameraMatrix(eye, width / height);
    for (const mesh of meshes.values()) gpu.draw("solid", mesh.buffers, mesh.count, { mvp });
    gpu.end();
  }

  function schedule() {
    if (!disposed && !frame) frame = requestAnimationFrame(() => {
      try { draw(); } catch (error) {
        document.querySelector("#error").textContent = error.message;
        console.error(error);
      }
    });
  }

  canvas.addEventListener("pointerdown", event => {
    if (pointer !== null || event.button !== 0) return;
    pointer = event.pointerId;
    canvas.setPointerCapture(pointer);
  }, { signal: events.signal });
  canvas.addEventListener("pointermove", event => {
    if (pointer !== event.pointerId) return;
    yaw -= event.movementX * 0.008;
    pitch = Math.max(-1.3, Math.min(1.3, pitch + event.movementY * 0.008));
    schedule();
  }, { signal: events.signal });
  const stopDrag = event => {
    if (pointer === event.pointerId) pointer = null;
  };
  canvas.addEventListener("pointerup", stopDrag, { signal: events.signal });
  canvas.addEventListener("pointercancel", stopDrag, { signal: events.signal });
  canvas.addEventListener("lostpointercapture", stopDrag, { signal: events.signal });
  canvas.addEventListener("wheel", event => {
    event.preventDefault();
    distance = Math.max(5, Math.min(100, distance * Math.exp(event.deltaY * 0.001)));
    schedule();
  }, { signal: events.signal, passive: false });
  const resize = new ResizeObserver(schedule);
  resize.observe(canvas);

  return {
    update(updates) {
      if (disposed) return;
      for (const update of updates) {
        const key = `${update.x},${update.y},${update.z}`;
        const previous = meshes.get(key);
        if (previous) release(previous);
        meshes.delete(key);
        if (update.count === 0) continue;
        const buffers = [update.positions, update.colors, update.normals].map(values => gpu.buffer(new Float32Array(values)));
        meshes.set(key, { buffers, count: update.count });
      }
      schedule();
    },
    dispose() {
      if (disposed) return;
      disposed = true;
      cancelAnimationFrame(frame);
      events.abort();
      resize.disconnect();
      for (const mesh of meshes.values()) release(mesh);
      meshes.clear();
      gpu.dispose();
    },
  };
}
