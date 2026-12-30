///|
/// Padded chunk sampling: resolves block render data and light at any
/// coordinate, treating out-of-bounds voxels as air under open sky.
priv struct PaddedChunk {
  registry : @block.RenderRegistry
  data : Array[UInt32]
  light : Bytes
  size : Int32
  pad : Int32
  base_len : Int32
  pad_len : Int32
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
  let pad = size + 2
  Some({
    registry,
    data,
    light,
    size,
    pad,
    base_len: size * size * size,
    pad_len: pad * pad * pad,
    air_block,
  })
}

///|
fn PaddedChunk::sample_index(
  self : PaddedChunk,
  length : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Int32? {
  let (stride, offset) = if length == self.base_len {
    (self.size, 0)
  } else if length == self.pad_len {
    (self.pad, 1)
  } else {
    return None
  }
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
  guard self.sample_index(self.data.length(), x, y, z) is Some(index) else {
    self.air_block
  }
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
  let levels = match self.sample_index(self.light.length(), x, y, z) {
    Some(index) => self.light[index]
    None => @util.pack_light(15, 0)
  }
  // Bias the one-cell halo into three unsigned bytes, exact in a vertex Float.
  let cell = (x + 1) | ((y + 1) << 8) | ((z + 1) << 16)
  { levels, cell }
}
