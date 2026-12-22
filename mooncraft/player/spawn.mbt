///|
/// Spawn probe chunk X coordinate.
pub const SPAWN_CHUNK_X : Int32 = 0

///|
/// Spawn probe chunk Z coordinate.
pub const SPAWN_CHUNK_Z : Int32 = 0

///|
/// Spawn probe local X in chunk.
pub const SPAWN_LOCAL_X : Int32 = @level.CHUNK_X_SIZE / 2

///|
/// Spawn probe local Z in chunk.
pub const SPAWN_LOCAL_Z : Int32 = @level.CHUNK_Z_SIZE / 2

///|
/// Spawn Y offset above detected surface.
pub const SPAWN_SURFACE_OFFSET : Int32 = 3

///|
/// Fallback Y used when no surface is found.
pub const SPAWN_FALLBACK_Y : Int32 = @level.CHUNK_Y_SIZE

///|
/// Initial horizontal view angle, aimed toward the demo entity area.
pub const SPAWN_YAW : Double = 0.7853981633974483

///|
/// Initial vertical view angle, aimed near entity torso height.
pub const SPAWN_PITCH : Double = -0.12

///|
pub fn compute_spawn_position(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  chunk_min_y : Int32,
  chunk_max_y : Int32,
  chunk_x : Int32,
  chunk_z : Int32,
  local_x : Int32,
  local_z : Int32,
  surface_offset : Int32,
  fallback_y : Int32,
) -> @level.SpawnResult {
  let surface_y = @level.find_surface_y(
    chunk_map, size, chunk_min_y, chunk_max_y, chunk_x, chunk_z, local_x, local_z,
  )
  let base_y = surface_y.unwrap_or(fallback_y)
  let spawn_y = base_y + surface_offset
  let px = (chunk_x * size + local_x).to_double() + 0.5
  let py = spawn_y.to_double()
  let pz = (chunk_z * size + local_z).to_double() + 0.5
  let surface_out = surface_y.unwrap_or(-1)
  @level.SpawnResult::{ position: [px, py, pz], surface_y: surface_out, }
}
