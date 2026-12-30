///|
/// Finite world size (blocks).
pub const FINITE_WORLD_X_SIZE : Int32 = 256

///|
/// Finite world size (blocks).
pub const FINITE_WORLD_Y_SIZE : Int32 = 128

///|
/// Finite world size (blocks).
pub const FINITE_WORLD_Z_SIZE : Int32 = 256

///|
pub const FINITE_MIN_Y : Int32 = -FINITE_WORLD_Y_SIZE / 2

///|
pub const FINITE_MAX_Y : Int32 = -FINITE_MIN_Y - 1

///|
/// Finite sea level in the world's origin-centered coordinates.
pub const FINITE_SEA_LEVEL : Int32 = 0

///|
/// How many canonical terrain-field blocks one Finite block spans. The 384-tall
/// field compresses into this 128-tall world while keeping sea level centered.
pub const FINITE_TERRAIN_SCALE : Double = 3.0

///|
pub const FINITE_CHUNK_X_HALF : Int32 = FINITE_WORLD_X_SIZE / (2 * CHUNK_X_SIZE)

///|
pub const FINITE_CHUNK_Y_HALF : Int32 = FINITE_WORLD_Y_SIZE / (2 * CHUNK_Y_SIZE)

///|
pub const FINITE_CHUNK_Z_HALF : Int32 = FINITE_WORLD_Z_SIZE / (2 * CHUNK_Z_SIZE)

///|
fn is_chunk_in_finite_world(
  chunk_x : Int32,
  chunk_y : Int32,
  chunk_z : Int32,
) -> Bool {
  chunk_x >= -FINITE_CHUNK_X_HALF &&
  chunk_x < FINITE_CHUNK_X_HALF &&
  chunk_y >= -FINITE_CHUNK_Y_HALF &&
  chunk_y < FINITE_CHUNK_Y_HALF &&
  chunk_z >= -FINITE_CHUNK_X_HALF &&
  chunk_z < FINITE_CHUNK_X_HALF
}

///|
/// Whether this XZ column has real terrain. Finite is bounded, so columns past
/// its edges are generated as air; every other world type is unbounded.
fn World::is_column_generated(
  self : World,
  chunk_x : Int32,
  chunk_z : Int32,
) -> Bool {
  match self.kind {
    WorldType::Finite =>
      chunk_x >= -FINITE_CHUNK_X_HALF &&
      chunk_x < FINITE_CHUNK_X_HALF &&
      chunk_z >= -FINITE_CHUNK_Z_HALF &&
      chunk_z < FINITE_CHUNK_Z_HALF
    _ => true
  }
}

///|
fn ranges_overlap(
  min_a : Int32,
  max_a : Int32,
  min_b : Int32,
  max_b : Int32,
) -> Bool {
  !(max_a < min_b || max_b < min_a)
}

///|
/// The blueprint writes its air cells too, so the entire volume is reserved.
fn nether_spire_intersects(
  world : World,
  x : Int32,
  y : Int32,
  z : Int32,
  width~ : Int32 = 1,
  height~ : Int32 = 1,
  depth~ : Int32 = 1,
) -> Bool {
  let min_xz = -(@structure.NETHER_SPIRE_SIZE / 2)
  let max_xz = min_xz + @structure.NETHER_SPIRE_SIZE - 1
  guard ranges_overlap(min_xz, max_xz, x, x + width - 1) &&
    ranges_overlap(min_xz, max_xz, z, z + depth - 1) else {
    return false
  }
  let base_y = terrain_column(world, 0, 0).surface
  let min_y = base_y + @structure.NETHER_SPIRE_LAYER_Y_MIN
  let max_y = min_y + @structure.NETHER_SPIRE_HEIGHT - 1
  ranges_overlap(min_y, max_y, y, y + height - 1)
}

///|
fn place_nether_spire_in_chunk(world : World, chunk : Chunk) -> Unit {
  let base_y = terrain_column(world, 0, 0).surface
  let setter = fn(
    wx : Int32,
    wy : Int32,
    wz : Int32,
    internal_id : UInt32,
  ) -> Unit {
    Chunk::set_block(chunk, wx, wy, wz, internal_id)
  }
  @structure.place_nether_spire(setter, 0, base_y, 0)
}

///|
/// Place fixed structures that belong to a generated column. Finite hosts the
/// nether spire at the origin; other terrain types have none.
fn place_terrain_structures(world : World, chunks : Array[Chunk]) -> Unit {
  guard world.kind is WorldType::Finite else { return }
  for chunk in chunks {
    if nether_spire_intersects(
      world,
      chunk.x * CHUNK_X_SIZE,
      chunk.y * CHUNK_Y_SIZE,
      chunk.z * CHUNK_Z_SIZE,
      width=CHUNK_X_SIZE,
      height=CHUNK_Y_SIZE,
      depth=CHUNK_Z_SIZE,
    ) {
      place_nether_spire_in_chunk(world, chunk)
    }
  }
}

///|
/// Finite world terrain generation (256 x 128 x 256). Shares the modern
/// spline/noise pipeline with Infinite, compressed into the shorter world.
fn fill_finite(world : World, chunk : Chunk) -> Chunk {
  let chunk = fill_terrain(world, chunk)
  place_terrain_structures(world, [chunk])
  chunk
}
