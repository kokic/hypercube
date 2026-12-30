// Native WebGPU resource and render-pass ownership, shared by both launchers.
let devicePromise;
const activeRenderers = new WeakMap();
function requestDevice() {
  if (!devicePromise) {
    devicePromise = (async () => {
      if (!navigator.gpu) throw new Error("WebGPU is unavailable. Use a WebGPU browser on HTTPS or localhost.");
      const adapter = await navigator.gpu.requestAdapter({ powerPreference: "high-performance" });
      if (!adapter) throw new Error("No WebGPU adapter is available.");
      const device = await adapter.requestDevice();
      const renderers = new Set();
      activeRenderers.set(device, renderers);
      device.lost.then(info => {
        devicePromise = null;
        for (const renderer of renderers) {
          renderer.failure = new Error(`WebGPU device lost: ${info.message || info.reason}. Reload to restart.`);
        }
      });
      return device;
    })().catch(error => { devicePromise = null; throw error; });
  }
  return devicePromise;
}

// Keep this layout in sync with Uniforms in cubical/shader/common.mbt.
const UNIFORM_BYTES = 416;
const DRAWS_PER_PAGE = 256;
const OFFSETS = { mvp: 0, model: 16, view: 32, camera: 48, fog: 52, params: 56,
  tint: 60, grid: 64, color: 68, material: 72, right: 76, up: 80, forward: 84,
  zenith: 88, horizon: 92, sun: 96, offset: 100 };

function vertexBuffer(size, shaderLocation) {
  return { arrayStride: size * 4, attributes: [{ shaderLocation, offset: 0, format: `float32x${size}` }] };
}

// MeshData.colors interleaves RGBA, a sky/torch byte and a packed sample cell.
const blockLayout = [vertexBuffer(3, 0), {
  arrayStride: 6 * 4,
  attributes: [
    { shaderLocation: 1, offset: 0, format: "float32x4" },
    { shaderLocation: 4, offset: 16, format: "float32x2" },
  ],
}, vertexBuffer(2, 2)];
const particleLayout = {
  arrayStride: 8 * 4, stepMode: "instance",
  attributes: [
    { shaderLocation: 0, offset: 0, format: "float32x4" },
    { shaderLocation: 1, offset: 16, format: "float32x3" },
    { shaderLocation: 2, offset: 28, format: "float32" },
  ],
};
const LAYOUTS = { world: blockLayout, leaf: blockLayout, water: blockLayout, particle: [particleLayout],
  crack: [...blockLayout, vertexBuffer(2, 3)],
  item: [...blockLayout, vertexBuffer(3, 3)], gltf: [3, 3, 2].map(vertexBuffer),
  solid: [3, 3, 3].map(vertexBuffer), "solid-shadow": [3].map(vertexBuffer), outline: [3].map(vertexBuffer), sky: [] };

function usesVoxelLight(kind) {
  return kind === "world" || kind === "leaf" || kind === "water";
}

export async function createGpuRenderer(canvas, shaderSource, kinds, { alpha = false } = {}) {
  const device = await requestDevice();
  const context = canvas.getContext("webgpu");
  if (!context) throw new Error("Unable to create a WebGPU canvas context.");
  const format = navigator.gpu.getPreferredCanvasFormat();
  context.configure({ device, format, alphaMode: alpha ? "premultiplied" : "opaque" });
  const gpu = new GpuRenderer(device, context, canvas, format);
  device.pushErrorScope("validation");
  try {
    for (const kind of kinds) {
      const module = device.createShaderModule({ label: kind, code: shaderSource(kind) });
      const info = await module.getCompilationInfo();
      const errors = info.messages.filter(message => message.type === "error");
      if (errors.length) throw new Error(`${kind} WGSL: ${errors.map(e => `${e.lineNum}:${e.linePos} ${e.message}`).join("\n")}`);
      gpu.modules.set(kind, module);
      gpu.pipeline(kind);
    }
  } catch (error) {
    await device.popErrorScope();
    gpu.dispose();
    throw error;
  }
  const error = await device.popErrorScope();
  if (error) { gpu.dispose(); throw new Error(error.message); }
  return gpu;
}

class GpuRenderer {
  constructor(device, context, canvas, format) {
    Object.assign(this, { device, context, canvas, format });
    this.resources = new Set();
    this.modules = new Map();
    this.pipelines = new Map();
    this.pages = [];
    this.disposed = false;
    this.failure = null;
    this.stride = Math.ceil(UNIFORM_BYTES / device.limits.minUniformBufferOffsetAlignment) * device.limits.minUniformBufferOffsetAlignment;
    this.uniformLayout = device.createBindGroupLayout({ entries: [{ binding: 0,
      visibility: GPUShaderStage.VERTEX | GPUShaderStage.FRAGMENT,
      buffer: { type: "uniform", hasDynamicOffset: true, minBindingSize: UNIFORM_BYTES } }] });
    this.textureLayout = device.createBindGroupLayout({ entries: [
      { binding: 0, visibility: GPUShaderStage.FRAGMENT, texture: {} },
      { binding: 1, visibility: GPUShaderStage.FRAGMENT, sampler: {} },
      { binding: 2, visibility: GPUShaderStage.FRAGMENT, texture: {} },
      { binding: 3, visibility: GPUShaderStage.FRAGMENT, sampler: {} },
    ] });
    this.pipelineLayout = device.createPipelineLayout({ bindGroupLayouts: [this.uniformLayout, this.textureLayout] });
    this.lightLayout = device.createBindGroupLayout({ entries: [
      { binding: 0, visibility: GPUShaderStage.VERTEX, texture: { viewDimension: "3d", sampleType: "uint" } },
    ] });
    this.blockPipelineLayout = device.createPipelineLayout({
      bindGroupLayouts: [this.uniformLayout, this.textureLayout, this.lightLayout] });
    this.shadowLayout = device.createBindGroupLayout({ entries: [
      { binding: 0, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: "depth" } },
      { binding: 1, visibility: GPUShaderStage.FRAGMENT, sampler: { type: "comparison" } },
    ] });
    this.solidPipelineLayout = device.createPipelineLayout({
      bindGroupLayouts: [this.uniformLayout, this.textureLayout, this.shadowLayout] });
    this.shadowPipelineLayout = device.createPipelineLayout({ bindGroupLayouts: [this.uniformLayout] });
    this.white = this.texturePixels(new Uint8Array([255, 255, 255, 255]), 1, 1);
    this.onError = event => {
      this.failure = new Error(event.error.message);
      console.error(this.failure);
    };
    device.addEventListener("uncapturederror", this.onError);
    activeRenderers.get(device).add(this);
  }

  pipeline(kind, options = {}) {
    const shadow = kind === "solid-shadow";
    const blend = options.blend ?? (kind === "water" || kind === "crack");
    const frontFace = options.frontFace ?? "cw";
    const cullMode = options.cullMode ?? (kind === "sky" || kind === "outline" || kind === "item" ? "none" : "back");
    const depthWriteEnabled = options.depthWrite ?? (!blend && kind !== "sky" && kind !== "outline");
    const key = `${kind}:${blend}:${frontFace}:${cullMode}:${depthWriteEnabled}`;
    if (this.pipelines.has(key)) return this.pipelines.get(key);
    const module = this.modules.get(kind);
    const target = { format: this.format };
    if (blend) target.blend = {
      color: { srcFactor: "src-alpha", dstFactor: "one-minus-src-alpha", operation: "add" },
      alpha: { srcFactor: "src-alpha", dstFactor: "one-minus-src-alpha", operation: "add" },
    };
    const pipeline = this.device.createRenderPipeline({ label: key,
      layout: shadow ? this.shadowPipelineLayout : kind === "solid" ? this.solidPipelineLayout :
        usesVoxelLight(kind) ? this.blockPipelineLayout : this.pipelineLayout,
      vertex: { module, entryPoint: "vs", buffers: LAYOUTS[kind] },
      fragment: shadow ? undefined : { module, entryPoint: "fs", targets: [target] },
      primitive: { topology: kind === "outline" ? "line-list" : "triangle-list", frontFace, cullMode },
      depthStencil: { format: shadow ? "depth32float" : "depth24plus", depthWriteEnabled,
        depthCompare: kind === "sky" ? "always" : kind === "outline" ? "less-equal" :
          kind === "crack" ? "equal" : "less",
        depthBias: shadow ? 2 : 0, depthBiasSlopeScale: shadow ? 2 : 0 },
      multisample: { count: shadow ? 1 : 4 },
    });
    this.pipelines.set(key, pipeline);
    return pipeline;
  }

  buffer(data, usage = GPUBufferUsage.VERTEX) {
    if (this.disposed) throw new Error("Renderer has been disposed.");
    const buffer = this.device.createBuffer({ size: Math.max(4, Math.ceil(data.byteLength / 4) * 4),
      usage: usage | GPUBufferUsage.COPY_DST, mappedAtCreation: true });
    new Uint8Array(buffer.getMappedRange()).set(new Uint8Array(data.buffer, data.byteOffset, data.byteLength));
    buffer.unmap();
    this.resources.add(buffer);
    return buffer;
  }

  release(resource) {
    if (!resource) return;
    const native = resource.texture ?? resource;
    native.destroy();
    this.resources.delete(native);
  }

  texture(width, height, sampler = {}, mipLevelCount = 1) {
    if (this.disposed) throw new Error("Renderer has been disposed.");
    const texture = this.device.createTexture({ size: [width, height], format: "rgba8unorm", mipLevelCount,
      usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.RENDER_ATTACHMENT });
    this.resources.add(texture);
    return { texture, view: texture.createView(), sampler: this.device.createSampler(sampler), groups: new WeakMap() };
  }

  texturePixels(pixels, width, height, filter = "nearest") {
    const result = this.texture(width, height, { magFilter: filter, minFilter: filter });
    this.device.queue.writeTexture({ texture: result.texture }, pixels, { bytesPerRow: width * 4 }, [width, height]);
    return result;
  }

  resizeLightTexture(size) {
    this.release(this.lightTexture);
    this.lightTexture = this.device.createTexture({ size: [size, size, size], dimension: "3d", format: "r8uint",
      usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST });
    this.resources.add(this.lightTexture);
    this.lightGroup = this.device.createBindGroup({ layout: this.lightLayout,
      entries: [{ binding: 0, resource: this.lightTexture.createView() }] });
  }

  setHeldLight(volume) {
    if (this.disposed) throw new Error("Renderer has been disposed.");
    if (volume === this.heldLight) return;
    this.heldLight = volume;
    if (!volume) return;
    const { size, levels } = volume;
    if (this.lightTexture?.width !== size) this.resizeLightTexture(size);
    this.device.queue.writeTexture({ texture: this.lightTexture }, levels,
      { bytesPerRow: size, rowsPerImage: size }, [size, size, size]);
  }

  createShadowMap(size = 2048) {
    if (this.disposed) throw new Error("Renderer has been disposed.");
    const texture = this.device.createTexture({ size: [size, size], format: "depth32float",
      usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.RENDER_ATTACHMENT });
    this.resources.add(texture);
    const view = texture.createView();
    const sampler = this.device.createSampler({ compare: "less-equal", minFilter: "linear", magFilter: "linear",
      addressModeU: "clamp-to-edge", addressModeV: "clamp-to-edge" });
    const group = this.device.createBindGroup({ layout: this.shadowLayout, entries: [
      { binding: 0, resource: view }, { binding: 1, resource: sampler },
    ] });
    return { texture, view, group };
  }

  textureImage(image, min = 9728, mag = 9728, wrapS = 33071, wrapT = 33071) {
    const addressMode = value => value === 10497 ? "repeat" : value === 33648 ? "mirror-repeat" : "clamp-to-edge";
    const width = image.naturalWidth || image.width, height = image.naturalHeight || image.height;
    const levels = min >= 9984 && min <= 9987 ? Math.floor(Math.log2(Math.max(width, height))) + 1 : 1;
    const result = this.texture(width, height, { addressModeU: addressMode(wrapS), addressModeV: addressMode(wrapT),
      magFilter: mag === 9728 ? "nearest" : "linear",
      minFilter: [9728, 9984, 9986].includes(min) ? "nearest" : "linear",
      mipmapFilter: min >= 9986 ? "linear" : "nearest" }, levels);
    try {
      const source = document.createElement("canvas");
      for (let level = 0; level < levels; level++) {
        source.width = Math.max(1, width >> level); source.height = Math.max(1, height >> level);
        source.getContext("2d").drawImage(image, 0, 0, source.width, source.height);
        this.device.queue.copyExternalImageToTexture({ source, flipY: false },
          { texture: result.texture, mipLevel: level, premultipliedAlpha: false }, [source.width, source.height]);
      }
      return result;
    } catch (error) {
      this.release(result);
      throw error;
    }
  }

  createGltfMesh(positions, normals, uvs, indices) {
    let index = null, indexFormat = null;
    if (indices.length) {
      indexFormat = indices.some(value => value > 65535) ? "uint32" : "uint16";
      index = this.buffer(indexFormat === "uint32" ? Uint32Array.from(indices) : Uint16Array.from(indices), GPUBufferUsage.INDEX);
    }
    return { buffers: [positions, normals, uvs].map(data => this.buffer(data)), index, indexFormat,
      count: indices.length || positions.length / 3 };
  }

  releaseMesh(mesh) { for (const buffer of mesh.buffers) this.release(buffer); this.release(mesh.index); }

  beginShadow(shadow) {
    if (this.failure) throw this.failure;
    if (this.disposed) throw new Error("Renderer has been disposed.");
    for (const page of this.pages) page.used = 0;
    this.drawCount = 0;
    this.encoder = this.device.createCommandEncoder();
    this.pass = this.encoder.beginRenderPass({ colorAttachments: [],
      depthStencilAttachment: { view: shadow.view, depthClearValue: 1, depthLoadOp: "clear", depthStoreOp: "store" } });
  }

  begin(clear = [0, 0, 0, 1], foreground) {
    if (this.failure) throw this.failure;
    if (this.disposed) throw new Error("Renderer has been disposed.");
    const { width, height } = this.canvas;
    if (!this.depth || width !== this.width || height !== this.height) {
      this.depth?.destroy(); this.color?.destroy();
      this.width = width; this.height = height;
      this.depth = this.device.createTexture({ size: [width, height], format: "depth24plus", sampleCount: 4, usage: GPUTextureUsage.RENDER_ATTACHMENT });
      this.color = this.device.createTexture({ size: [width, height], format: this.format, sampleCount: 4, usage: GPUTextureUsage.RENDER_ATTACHMENT });
    }
    for (const page of this.pages) page.used = 0;
    this.drawCount = 0;
    this.encoder = this.device.createCommandEncoder();
    this.foreground = foreground;
    this.beginColorPass(clear);
  }

  beginColorPass(clear) {
    const preserve = !!this.foreground;
    this.pass = this.encoder.beginRenderPass({ colorAttachments: [{ view: this.color.createView(),
      resolveTarget: preserve ? undefined : this.context.getCurrentTexture().createView(),
      clearValue: clear, loadOp: clear ? "clear" : "load", storeOp: preserve ? "store" : "discard" }],
      depthStencilAttachment: { view: this.depth.createView(), depthClearValue: 1, depthLoadOp: "clear", depthStoreOp: "discard" } });
  }

  // Each draw keeps its own aligned slice until submission; queue writes to one
  // shared slot would make every draw observe the final object's uniforms.
  uniforms(values, sectionOrigin) {
    const pageIndex = Math.floor(this.drawCount / DRAWS_PER_PAGE);
    const slot = this.drawCount++ % DRAWS_PER_PAGE;
    if (!this.pages[pageIndex]) {
      const data = new Float32Array(this.stride * DRAWS_PER_PAGE / 4);
      const buffer = this.buffer(data, GPUBufferUsage.UNIFORM);
      const group = this.device.createBindGroup({ layout: this.uniformLayout,
        entries: [{ binding: 0, resource: { buffer, size: UNIFORM_BYTES } }] });
      this.pages[pageIndex] = { data, buffer, group, used: 0 };
    }
    const page = this.pages[pageIndex], offset = slot * this.stride;
    const base = offset / 4;
    page.data.fill(0, base, base + UNIFORM_BYTES / 4);
    for (const [name, value] of Object.entries(values)) page.data.set(value, base + OFFSETS[name]);
    // Block shaders use offset.xyz for section-to-volume translation. Without a
    // section or a light, the zero-sized volume excludes even the origin cell.
    if (sectionOrigin && this.heldLight) {
      const { origin, size } = this.heldLight;
      const start = base + OFFSETS.offset;
      page.data[start] = sectionOrigin[0] - origin.x;
      page.data[start + 1] = sectionOrigin[1] - origin.y;
      page.data[start + 2] = sectionOrigin[2] - origin.z;
      page.data[start + 3] = size;
    }
    page.used = offset + UNIFORM_BYTES;
    this.pass.setBindGroup(0, page.group, [offset]);
  }

  draw(kind, buffers, count, values, texture = this.white, tint = this.white, options = {}) {
    if (!count) return;
    this.pass.setPipeline(this.pipeline(kind, options));
    this.uniforms(values, options.sectionOrigin);
    if (kind !== "solid-shadow") {
      let group = texture.groups.get(tint);
      if (!group) {
        group = this.device.createBindGroup({ layout: this.textureLayout, entries: [
          { binding: 0, resource: texture.view }, { binding: 1, resource: texture.sampler },
          { binding: 2, resource: tint.view }, { binding: 3, resource: tint.sampler },
        ] });
        texture.groups.set(tint, group);
      }
      this.pass.setBindGroup(1, group);
    }
    if (kind === "solid") this.pass.setBindGroup(2, options.shadow.group);
    if (usesVoxelLight(kind)) {
      // WebGPU requires a binding even for unlit draws such as leaf icons.
      if (!this.lightGroup) this.resizeLightTexture(1);
      this.pass.setBindGroup(2, this.lightGroup);
    }
    buffers.forEach((buffer, slot) => this.pass.setVertexBuffer(slot, buffer));
    if (options.index) {
      this.pass.setIndexBuffer(options.index, options.indexFormat);
      this.pass.drawIndexed(count);
    } else this.pass.draw(count, options.instanceCount ?? 1);
  }

  drawParticles(instances, worldUniforms, view, { rain = false } = {}) {
    if (!instances.byteLength) return;
    // Both uploads precede command submission; the two draws cannot share a slot.
    const slot = rain ? "rainBuffer" : "particleBuffer";
    const capacity = this[slot]?.size ?? 0;
    if (instances.byteLength > capacity) {
      this.release(this[slot]);
      this[slot] = this.device.createBuffer({
        size: Math.max(instances.byteLength, capacity * 2),
        usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST,
      });
      this.resources.add(this[slot]);
    }
    this.device.queue.writeBuffer(this[slot], 0, instances);
    this.draw("particle", [this[slot]], 6, { ...worldUniforms, view, material: [rain ? 1 : 0] },
      this.white, this.white, { blend: rain, instanceCount: instances.byteLength / particleLayout.arrayStride });
  }

  drawGltf(mesh, model, view, mvp, fog, near, far, texture, hasTexture, color, mask, cutoff, light, blend, mirrored, doubleSided) {
    this.draw("gltf", mesh.buffers, mesh.count, { model, view, mvp, fog,
      color, params: [near, far, blend ? 1 : 0, 0], material: [hasTexture ? 1 : 0, mask ? 1 : 0, cutoff, light] },
      texture, this.white, { blend, frontFace: mirrored ? "cw" : "ccw", cullMode: doubleSided ? "none" : "back",
        index: mesh.index, indexFormat: mesh.indexFormat });
  }

  end() {
    this.pass.end();
    if (this.foreground) {
      // Preserve the multisampled scene but start with fresh depth. Both passes
      // share the encoder and uniform pages; only the last resolves to canvas.
      const draw = this.foreground;
      this.foreground = null;
      this.beginColorPass();
      draw();
      this.pass.end();
    }
    for (const page of this.pages) if (page.used) this.device.queue.writeBuffer(page.buffer, 0, page.data.buffer, 0, page.used);
    this.device.queue.submit([this.encoder.finish()]);
    this.pass = null;
  }

  dispose() {
    if (this.disposed) return;
    this.disposed = true;
    this.device.removeEventListener("uncapturederror", this.onError);
    activeRenderers.get(this.device).delete(this);
    for (const resource of this.resources) resource.destroy();
    this.resources.clear(); this.pages.length = 0; this.pipelines.clear();
    this.heldLight = this.lightGroup = this.lightTexture = null;
    this.depth?.destroy(); this.color?.destroy(); this.context.unconfigure();
  }
}
