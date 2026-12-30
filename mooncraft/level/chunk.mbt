///|
pub struct Chunk {
  x : Int32
  y : Int32
  z : Int32
  tile_map : Array[UInt32]
}

///|
pub fn Chunk::new(x : Int32, y : Int32, z : Int32) -> Chunk {
  let size = CHUNK_X_SIZE * CHUNK_Y_SIZE * CHUNK_Z_SIZE
  Chunk::{ x, y, z, tile_map: Array::make(size, 0), }
}

///|
pub fn Chunk::chunk_key(self : Chunk) -> String {
  chunk_key_by_chunk_xyz(self.x, self.y, self.z)
}

///|
pub fn Chunk::get_tile(
  self : Chunk,
  block_rx : Int32,
  block_ry : Int32,
  block_rz : Int32,
) -> UInt32 {
  let idx = get_linear_block_index(block_rx, block_ry, block_rz)
  self.tile_map[idx]
}

///|
pub fn Chunk::update_tile_map(
  self : Chunk,
  block_rx : Int32,
  block_ry : Int32,
  block_rz : Int32,
  internal_id : UInt32,
) -> Unit {
  let idx = get_linear_block_index(block_rx, block_ry, block_rz)
  self.tile_map[idx] = internal_id
}

///|
pub fn Chunk::in_other_chunk(
  block_rx : Int32,
  block_ry : Int32,
  block_rz : Int32,
) -> Bool {
  block_rx < 0 ||
  block_rx >= CHUNK_X_SIZE ||
  block_ry < 0 ||
  block_ry >= CHUNK_Y_SIZE ||
  block_rz < 0 ||
  block_rz >= CHUNK_Z_SIZE
}

///|
pub fn Chunk::block_rxyz_to_block_xyz(
  self : Chunk,
  block_rx : Int32,
  block_ry : Int32,
  block_rz : Int32,
) -> (Int32, Int32, Int32) {
  (
    block_rx + self.x * CHUNK_X_SIZE,
    block_ry + self.y * CHUNK_Y_SIZE,
    block_rz + self.z * CHUNK_Z_SIZE,
  )
}

///|
pub fn Chunk::set_block(
  chunk : Chunk,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  internal_id : UInt32,
  structure_air~ : Map[(Int32, Int32, Int32), Bool]? = None,
) -> Unit {
  let base_x = chunk.x * CHUNK_X_SIZE
  let base_y = chunk.y * CHUNK_Y_SIZE
  let base_z = chunk.z * CHUNK_Z_SIZE
  guard wx >= base_x && wx < base_x + CHUNK_X_SIZE else { () }
  guard wy >= base_y && wy < base_y + CHUNK_Y_SIZE else { () }
  guard wz >= base_z && wz < base_z + CHUNK_Z_SIZE else { () }
  let rx = wx - base_x
  let ry = wy - base_y
  let rz = wz - base_z
  if structure_air is Some(cells) {
    // A foundation may cut into a bank before placing a wall in the same
    // cell. Only its contents before the first write establish prior air.
    let key = (wx, wy, wz)
    if !cells.contains(key) {
      cells[key] = chunk.get_tile(rx, ry, rz) == @schema.AIR_ID
    }
  }
  chunk.update_tile_map(rx, ry, rz, internal_id)
}
