///|
/// Get chunk data from the chunk map by chunk key.
/// Returns None when the chunk is missing.
pub fn get_chunk_data(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  key : String,
) -> Array[UInt32]? {
  chunk_map.get(key)
}

///|
/// Read the block internal_id at world coordinates (wx, wy, wz).
/// Returns None if the owning chunk is not loaded.
pub fn get_block_id(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> UInt32? {
  let address = BlockAddress::new(size, wx, wy, wz)
  chunk_map.get(address.chunk_key()).map(data => data[address.index(size)])
}

///|
pub fn is_water_at(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Bool {
  get_block_id(chunk_map, size, wx, wy, wz)
  .bind(id => @block.lookup_by_internal_id(id))
  .map_or(false, block => block.is_water())
}

///|
pub fn is_lava_at(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Bool {
  get_block_id(chunk_map, size, wx, wy, wz)
  .bind(id => @block.lookup_by_internal_id(id))
  .map_or(false, block => block.is_lava())
}

///|
pub fn is_cactus_at(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Bool {
  get_block_id(chunk_map, size, wx, wy, wz)
  .bind(id => @block.lookup_by_internal_id(id))
  .map_or(false, block => block.is_cactus())
}

///|
/// Single-cell edits must not split a door or remove its support.
pub fn BlockInteraction::set_block_id(
  self : BlockInteraction,
  pos : @schema.BlockPos,
  id : @schema.InternalID,
) -> Array[String]? {
  guard self.block_at(pos) is Some(current) else { None }
  if current != id {
    guard @block.door_pair(current) is None && @block.door_pair(id) is None else {
      return None
    }
    let above = @geometry.FaceName::PosY.neighbor(pos)
    if current != @schema.AIR_ID && !@block.has_full_horizontal_face(id, PosY) &&
      self.world.contains_y(above.y) {
      guard self.block_at(above) is Some(block) &&
        !(@block.door_pair(block) is Some({ is_upper: false, .. })) else {
        return None
      }
    }
  }
  self.commit_block_id(pos.x, pos.y, pos.z, id)
}

///|
/// Apply one cell after its containing edit has resolved paired structures.
/// A repeated write is a successful no-op even for an occupied container.
pub fn BlockInteraction::commit_block_id(
  self : BlockInteraction,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  id : UInt32,
) -> Array[String]? {
  guard self.world.can_edit_block(wx, wy, wz) else { None }
  let size = self.size
  let chunk_map = self.chunk_map
  let address = BlockAddress::new(size, wx, wy, wz)
  let key = address.chunk_key()
  guard chunk_map.get(key) is Some(data) else { None }
  let index = address.index(size)
  guard data[index] != id else { Some([]) }
  if (self.has_container_contents)(wx, wy, wz) {
    return None
  }
  data[index] = id
  @ffi.notify_block_changed(wx, wy, wz, id)
  let keys : Array[String] = []
  for (cx, cy, cz) in address.affected_chunks(size) {
    let affected = chunk_key_by_chunk_xyz(cx, cy, cz)
    if affected == key || chunk_map.contains(affected) {
      keys.push(affected)
    }
  }
  Some(keys)
}

///|
/// Build padded block data for one chunk (size+2)^3.
/// Border voxels are sampled from neighbor chunks; missing chunks use `air_id`.
pub fn build_chunk_data_padded(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  cx : Int32,
  cy : Int32,
  cz : Int32,
  air_id : UInt32,
) -> Array[UInt32] {
  @storage.build_padded_region(
    size,
    size,
    (cx * size, cy * size, cz * size),
    air_id,
    (x, y, z) => chunk_map.get(chunk_key_by_chunk_xyz(x, y, z)),
  )
}
