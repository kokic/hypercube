///|
/// Padded chunk sampling: resolves block render data and light at any
/// coordinate, treating out-of-bounds voxels as air under open sky.
priv struct PaddedChunk {
  registry : @block.RenderRegistry
  size : Int32
  data : Array[UInt32]
  data_stride : Int32
  data_offset : Int32
  light : Bytes?
  light_stride : Int32
  light_offset : Int32
  air_block : @block.RenderBlock
}

///|
fn PaddedChunk::new(
  registry : @block.RenderRegistry,
  data : Array[UInt32],
  light : Bytes,
  size : Int32,
) -> PaddedChunk? {
  guard registry.get_by_name(@schema.AIR_NAME) is Some(air_block) else { None }
  // Fixed lighting omits the halo even when blocks have one. Item meshes
  // can use either block layout and have no light samples.
  let pad = size + 2
  let base_len = size * size * size
  let pad_len = pad * pad * pad
  let padded_data = data.length() == pad_len
  guard padded_data || data.length() == base_len else { None }
  let padded_light = light.length() == pad_len
  Some({
    registry,
    size,
    data,
    data_stride: if padded_data { pad } else { size },
    data_offset: if padded_data { 1 } else { 0 },
    light: if padded_light || light.length() == base_len {
      Some(light)
    } else {
      None
    },
    light_stride: if padded_light { pad } else { size },
    light_offset: if padded_light { 1 } else { 0 },
    air_block,
  })
}

///|
fn sample_index(
  stride : Int32,
  offset : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Int32? {
  let px = x + offset
  let py = y + offset
  let pz = z + offset
  guard px >= 0 &&
    px < stride &&
    py >= 0 &&
    py < stride &&
    pz >= 0 &&
    pz < stride else {
    None
  }
  Some((py * stride + pz) * stride + px)
}

///|
fn PaddedChunk::block(
  self : PaddedChunk,
  x : Int32,
  y : Int32,
  z : Int32,
) -> @block.RenderBlock {
  guard sample_index(self.data_stride, self.data_offset, x, y, z)
    is Some(index) else { self.air_block }
  self.registry.get_by_internal_id(self.data[index]).unwrap_or(self.air_block)
}

///|
priv struct LightSample {
  levels : Byte
  cell : Int32
}

///|
fn PaddedChunk::light(
  self : PaddedChunk,
  x : Int32,
  y : Int32,
  z : Int32,
) -> LightSample {
  let levels = if self.light is Some(samples) &&
    sample_index(self.light_stride, self.light_offset, x, y, z) is Some(index) {
    samples[index]
  } else {
    @util.pack_light(15, 0)
  }
  // Bias the one-cell halo into three unsigned bytes, exact in a vertex Float.
  let cell = (x + 1) | ((y + 1) << 8) | ((z + 1) << 16)
  { levels, cell }
}
