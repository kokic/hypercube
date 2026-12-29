///|
/// Design world size (blocks) on each horizontal axis.
pub const DESIGN_WORLD_X_SIZE : Int32 = 128

///|
/// Design world size (blocks) on the vertical axis.
pub const DESIGN_WORLD_Y_SIZE : Int32 = 128

///|
/// Design world size (blocks) on each horizontal axis.
pub const DESIGN_WORLD_Z_SIZE : Int32 = 128

///|
pub const DESIGN_MIN_Y : Int32 = -DESIGN_WORLD_Y_SIZE / 2

///|
pub const DESIGN_MAX_Y : Int32 = -DESIGN_MIN_Y - 1

///|
/// Inclusive corners shared by editing and blueprint capture. The generated
/// grass floor supports placement but is not part of the player's work.
pub let design_canvas_min : @schema.BlockPos = @schema.BlockPos(
  -DESIGN_WORLD_X_SIZE / 2,
  DESIGN_MIN_Y + 1,
  -DESIGN_WORLD_Z_SIZE / 2,
)

///|
pub let design_canvas_max : @schema.BlockPos = @schema.BlockPos(
  DESIGN_WORLD_X_SIZE / 2 - 1,
  DESIGN_MAX_Y,
  DESIGN_WORLD_Z_SIZE / 2 - 1,
)

///|
fn design_canvas_contains(x : Int32, y : Int32, z : Int32) -> Bool {
  x >= design_canvas_min.x &&
  x <= design_canvas_max.x &&
  y >= design_canvas_min.y &&
  y <= design_canvas_max.y &&
  z >= design_canvas_min.z &&
  z <= design_canvas_max.z
}

///|
const DESIGN_CHUNK_X_HALF : Int32 = DESIGN_WORLD_X_SIZE / (2 * CHUNK_X_SIZE)

///|
const DESIGN_CHUNK_Y_HALF : Int32 = DESIGN_WORLD_Y_SIZE / (2 * CHUNK_Y_SIZE)

///|
const DESIGN_CHUNK_Z_HALF : Int32 = DESIGN_WORLD_Z_SIZE / (2 * CHUNK_Z_SIZE)

///|
fn is_chunk_in_design_world(
  chunk_x : Int32,
  chunk_y : Int32,
  chunk_z : Int32,
) -> Bool {
  chunk_x >= -DESIGN_CHUNK_X_HALF &&
  chunk_x < DESIGN_CHUNK_X_HALF &&
  chunk_y >= -DESIGN_CHUNK_Y_HALF &&
  chunk_y < DESIGN_CHUNK_Y_HALF &&
  chunk_z >= -DESIGN_CHUNK_Z_HALF &&
  chunk_z < DESIGN_CHUNK_Z_HALF
}

///|
/// Design world generation: an empty 128x128x128 volume with a grass floor.
fn fill_design(_world : World, chunk : Chunk) -> Chunk {
  let air = @schema.AIR_ID
  let grass = @block.lookup_by_name("grass").unwrap().internal_id()
  for rx in 0..<CHUNK_X_SIZE {
    for rz in 0..<CHUNK_Z_SIZE {
      for ry in 0..<CHUNK_Y_SIZE {
        let (_, wy, _) = chunk.block_rxyz_to_block_xyz(rx, ry, rz)
        let tile = if wy == DESIGN_MIN_Y { grass } else { air }
        chunk.update_tile_map(rx, ry, rz, tile)
      }
    }
  }
  chunk
}

///|
/// World Y of the grass floor of the design world.
pub fn design_surface_height() -> Int32 {
  DESIGN_MIN_Y
}
