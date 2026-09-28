function normalizeBiomeTintSample(value) {
  if (!Array.isArray(value) || value.length < 4) return [1, 1, 1, 1];
  return value.map((v) => { const n = Number(v); return Number.isFinite(n) ? n : 1; });
}

function toColorByte(value) {
  const v = Number.isFinite(value) ? value : 1;
  const scaled = Math.round(Math.min(1, Math.max(0, v)) * 255);
  return scaled & 0xff;
}

export function createBiomeTints(gl, textures, size) {
  const rawWaterLayer = textures?.textureIndex?.get("water_still");
  const waterLayer = Number.isFinite(Number(rawWaterLayer))
    ? Number(rawWaterLayer)
    : -1;
  const getWaterTintAt = typeof window.mcGetWaterTint === "function"
    ? window.mcGetWaterTint
    : null;
  const rawWaterTintStep = Number(window.mcWaterTintGridStep ?? 4);
  const waterTintGridStep = Number.isFinite(rawWaterTintStep)
    ? Math.max(1, Math.floor(rawWaterTintStep))
    : 4;
  const hasWaterTintLookup = !!getWaterTintAt && waterLayer >= 0;
  const waterTintTexture = hasWaterTintLookup ? gl.createTexture() : null;
  const getLeafTintAt = window.mcGetLeafTint;
  const leafTintTexture = typeof getLeafTintAt === "function" ? gl.createTexture() : null;
  const biomeTintLayers = [
    { texture: waterTintTexture, unit: gl.TEXTURE1, sample: getWaterTintAt, filter: gl.NEAREST },
    { texture: leafTintTexture, unit: gl.TEXTURE2, sample: getLeafTintAt, filter: gl.LINEAR },
  ].filter((layer) => layer.texture);
  const biomeTintState = {
    centerCx: Number.NaN,
    centerCz: Number.NaN,
    renderDistance: -1,
    originX: 0,
    originZ: 0,
    width: 1,
    height: 1,
    step: waterTintGridStep,
    valid: false,
  };
  const rebuildBiomeTintTextures = (centerCx, centerCz, renderDistance) => {
    if (biomeTintLayers.length === 0) return;
    const marginChunks = 2;
    const minChunkX = centerCx - renderDistance - marginChunks;
    const maxChunkX = centerCx + renderDistance + marginChunks;
    const minChunkZ = centerCz - renderDistance - marginChunks;
    const maxChunkZ = centerCz + renderDistance + marginChunks;
    const originX = minChunkX * size;
    const originZ = minChunkZ * size;
    const maxX = (maxChunkX + 1) * size - 1;
    const maxZ = (maxChunkZ + 1) * size - 1;
    const width = Math.max(1, Math.floor((maxX - originX) / waterTintGridStep) + 1);
    const height = Math.max(1, Math.floor((maxZ - originZ) / waterTintGridStep) + 1);
    for (const layer of biomeTintLayers) {
      const pixels = new Uint8Array(width * height * 4);
      let ptr = 0;
      for (let z = 0; z < height; z += 1) {
        const wz = originZ + z * waterTintGridStep;
        for (let x = 0; x < width; x += 1) {
          const wx = originX + x * waterTintGridStep;
          const tint = normalizeBiomeTintSample(layer.sample(wx, wz));
          pixels[ptr] = toColorByte(tint[0]);
          pixels[ptr + 1] = toColorByte(tint[1]);
          pixels[ptr + 2] = toColorByte(tint[2]);
          pixels[ptr + 3] = toColorByte(tint[3]);
          ptr += 4;
        }
      }
      gl.activeTexture(layer.unit);
      gl.bindTexture(gl.TEXTURE_2D, layer.texture);
      gl.texImage2D(
        gl.TEXTURE_2D,
        0,
        gl.RGBA,
        width,
        height,
        0,
        gl.RGBA,
        gl.UNSIGNED_BYTE,
        pixels,
      );
      gl.activeTexture(gl.TEXTURE0);
    }
    biomeTintState.centerCx = centerCx;
    biomeTintState.centerCz = centerCz;
    biomeTintState.renderDistance = renderDistance;
    biomeTintState.originX = originX;
    biomeTintState.originZ = originZ;
    biomeTintState.width = width;
    biomeTintState.height = height;
    biomeTintState.step = waterTintGridStep;
    biomeTintState.valid = true;
  };
  for (const layer of biomeTintLayers) {
    gl.activeTexture(layer.unit);
    gl.bindTexture(gl.TEXTURE_2D, layer.texture);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, layer.filter);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, layer.filter);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    gl.texImage2D(
      gl.TEXTURE_2D,
      0,
      gl.RGBA,
      1,
      1,
      0,
      gl.RGBA,
      gl.UNSIGNED_BYTE,
      new Uint8Array([255, 255, 255, 255]),
    );
    gl.activeTexture(gl.TEXTURE0);
  }

  return {
    state: biomeTintState,
    leafTexture: leafTintTexture,
    update(cx, cz, renderDistance) {
      if (biomeTintLayers.length > 0 &&
        (biomeTintState.centerCx !== cx || biomeTintState.centerCz !== cz ||
          biomeTintState.renderDistance !== renderDistance)) {
        rebuildBiomeTintTextures(cx, cz, renderDistance);
      }
    },
    bind() {
      for (const layer of biomeTintLayers) {
        gl.activeTexture(layer.unit);
        gl.bindTexture(gl.TEXTURE_2D, layer.texture);
      }
      gl.activeTexture(gl.TEXTURE0);
    },
    dispose() {
      for (const layer of biomeTintLayers) gl.deleteTexture(layer.texture);
    },
  };
}
