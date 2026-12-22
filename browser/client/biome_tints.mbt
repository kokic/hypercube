///|
const BIOME_TINT_GRID_STEP : Int32 = 4

///|
pub struct BiomeTintGrid {
  originX : Int32
  originZ : Int32
  width : Int32
  height : Int32
  step : Int32
  water : @ffi.Uint8Array
  leaf : @ffi.Uint8Array
}

///|
fn tint_byte(value : Float) -> Int32 {
  let value = value.to_double()
  if value.is_nan() || value.is_inf() || value >= 1.0 {
    255
  } else if value <= 0.0 {
    0
  } else {
    (value * 255.0).round().to_int()
  }
}

///|
fn write_tint(
  pixels : @ffi.Uint8Array,
  offset : Int32,
  tint : @util.Rgba,
) -> Unit {
  let (r, g, b, a) = tint
  pixels.set(offset, tint_byte(r))
  pixels.set(offset + 1, tint_byte(g))
  pixels.set(offset + 2, tint_byte(b))
  pixels.set(offset + 3, tint_byte(a))
}

///|
/// Share the tint climate sample between water and foliage; keep the world
/// surface-biome lookup used by water.
fn build_biome_tint_grid(
  world : @level.World,
  cx : Int32,
  cz : Int32,
  render_distance : Int32,
) -> BiomeTintGrid {
  let radius = render_distance + 2
  let size = @level.CHUNK_X_SIZE
  let origin_x = (cx - radius) * size
  let origin_z = (cz - radius) * size
  let width = ((radius * 2 + 1) * size - 1) / BIOME_TINT_GRID_STEP + 1
  let water = @ffi.Uint8Array::new(width * width * 4)
  let leaf = @ffi.Uint8Array::new(width * width * 4)
  for z in 0..<width {
    for x in 0..<width {
      let wx = origin_x + x * BIOME_TINT_GRID_STEP
      let wz = origin_z + z * BIOME_TINT_GRID_STEP
      let sample = world.climate_sample(wx, wz)
      let offset = (z * width + x) * 4
      write_tint(
        water,
        offset,
        @genus.Water::tint_for_sample(world.biome_at(wx, wz), sample),
      )
      write_tint(leaf, offset, @genus.OakLeaves::tint_for_sample(sample))
    }
  }
  {
    originX: origin_x,
    originZ: origin_z,
    width,
    height: width,
    step: BIOME_TINT_GRID_STEP,
    water,
    leaf,
  }
}
