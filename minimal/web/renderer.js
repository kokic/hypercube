import { createSolidProgram, cameraMatrix } from "./runtime.js";

export function createRenderer(canvas) {
  const gl = canvas.getContext("webgl2", { antialias: true });
  if (!gl) throw new Error("WebGL 2 is required to display this scene.");
  const program = createSolidProgram(gl);
  const matrixLocation = gl.getUniformLocation(program, "uMvp");
  const attributes = ["aPosition", "aColor", "aNormal"].map(name => gl.getAttribLocation(program, name));
  const meshes = new Map();
  const events = new AbortController();
  let yaw = 0.65;
  let pitch = 0.55;
  let distance = 32;
  let pointer = null;
  let frame = 0;
  let disposed = false;

  gl.enable(gl.DEPTH_TEST);
  gl.enable(gl.CULL_FACE);
  gl.frontFace(gl.CW);
  gl.clearColor(0.09, 0.13, 0.17, 1);

  function release(mesh) {
    gl.deleteVertexArray(mesh.vao);
    for (const buffer of mesh.buffers) gl.deleteBuffer(buffer);
  }

  function draw() {
    frame = 0;
    if (disposed) return;
    const scale = Math.min(window.devicePixelRatio || 1, 2);
    const width = Math.max(1, Math.round(canvas.clientWidth * scale));
    const height = Math.max(1, Math.round(canvas.clientHeight * scale));
    if (canvas.width !== width || canvas.height !== height) {
      canvas.width = width;
      canvas.height = height;
    }
    gl.viewport(0, 0, width, height);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    gl.useProgram(program);
    const radius = distance * Math.cos(pitch);
    const eye = [radius * Math.sin(yaw), 1 + distance * Math.sin(pitch), radius * Math.cos(yaw)];
    gl.uniformMatrix4fv(matrixLocation, false, cameraMatrix(eye, width / height));
    for (const mesh of meshes.values()) {
      gl.bindVertexArray(mesh.vao);
      gl.drawArrays(gl.TRIANGLES, 0, mesh.count);
    }
    gl.bindVertexArray(null);
  }

  function schedule() {
    if (!disposed && !frame) frame = requestAnimationFrame(draw);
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
        const vao = gl.createVertexArray();
        gl.bindVertexArray(vao);
        const buffers = [update.positions, update.colors, update.normals].map((values, index) => {
          const buffer = gl.createBuffer();
          gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
          gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(values), gl.STATIC_DRAW);
          gl.enableVertexAttribArray(attributes[index]);
          gl.vertexAttribPointer(attributes[index], 3, gl.FLOAT, false, 0, 0);
          return buffer;
        });
        meshes.set(key, { vao, buffers, count: update.count });
      }
      gl.bindVertexArray(null);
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
      gl.deleteProgram(program);
    },
  };
}
