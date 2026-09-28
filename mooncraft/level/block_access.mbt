///|
/// Get chunk data from the chunk map by chunk key.
/// Returns None when the chunk is missing.
pub fn get_chunk_data(
  chunk_map : @hashmap.HashMap[String, Array[UInt]],
  key : String,
) -> Array[UInt]? {
  chunk_map.get(key)
}

///|
/// Read the block internal_id at world coordinates (wx, wy, wz).
/// Returns None if the owning chunk is not loaded.
pub fn get_block_id(
  chunk_map : @hashmap.HashMap[String, Array[UInt]],
  size : Int,
  wx : Int,
  wy : Int,
  wz : Int,
) -> UInt? {
  let address = BlockAddress::new(size, wx, wy, wz)
  chunk_map.get(address.chunk_key()).map(data => data[address.index(size)])
}
///|
pub fn is_water_at(
  chunk_map : @hashmap.HashMap[String, Array[UInt]],
  size : Int,
  wx : Int,
  wy : Int,
  wz : Int,
) -> Bool {
  get_block_id(chunk_map, size, wx, wy, wz)
  .bind(id => @block.lookup_by_internal_id(id))
  .map_or(false, block => block.is_water())
}

///|
pub fn is_lava_at(
  chunk_map : @hashmap.HashMap[String, Array[UInt]],
  size : Int,
  wx : Int,
  wy : Int,
  wz : Int,
) -> Bool {
  get_block_id(chunk_map, size, wx, wy, wz)
  .bind(id => @block.lookup_by_internal_id(id))
  .map_or(false, block => block.is_lava())
}

///|
pub fn is_cactus_at(
  chunk_map : @hashmap.HashMap[String, Array[UInt]],
  size : Int,
  wx : Int,
  wy : Int,
  wz : Int,
) -> Bool {
  get_block_id(chunk_map, size, wx, wy, wz)
  .bind(id => @block.lookup_by_internal_id(id))
  .map_or(false, block => block.is_cactus())
}

///|
/// Update the block internal_id at world coordinates (wx, wy, wz).
/// Returns the list of chunk keys that need mesh rebuilds (self + neighbors).
pub fn set_block_id(
  chunk_map : @hashmap.HashMap[String, Array[UInt]],
  size : Int,
  wx : Int,
  wy : Int,
  wz : Int,
  id : UInt,
) -> Array[String] {
  let address = BlockAddress::new(size, wx, wy, wz)
  let key = address.chunk_key()
  guard chunk_map.get(key) is Some(data) else { [] }
  let index = address.index(size)
  guard data[index] != id else { [] }
  data[index] = id
  @ffi.notify_block_changed(wx, wy, wz, id)
  let keys : Array[String] = []
  for (cx, cy, cz) in address.affected_chunks(size) {
    let affected = chunk_key_by_chunk_xyz(cx, cy, cz)
    if affected == key || chunk_map.contains(affected) { keys.push(affected) }
  }
  keys
}
///|
/// Build padded block data for one chunk (size+2)^3.
/// Border voxels are sampled from neighbor chunks; missing chunks use `air_id`.
pub fn build_chunk_data_padded(
  chunk_map : @hashmap.HashMap[String, Array[UInt]],
  size : Int,
  cx : Int,
  cy : Int,
  cz : Int,
  air_id : UInt,
) -> Array[UInt] {
  @storage.build_padded_region(
    size, size, (cx * size, cy * size, cz * size), air_id,
    (x, y, z) => chunk_map.get(chunk_key_by_chunk_xyz(x, y, z)),
  )
}
