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
/// Use the same unloaded border as the mesh padding. The supplied definition
/// may be a proposed placement or a just-broken block, not the current cell.
pub fn bounds_at(
  block : @block.Block,
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
) -> @block.Bounds {
  block.bounds(face => {
    let (dx, dy, dz) = face.normal()
    get_block_id(chunk_map, size, x + dx, y + dy, z + dz).unwrap_or(@schema.AIR_ID)
  })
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
/// Irrigation is local to the four edges of the soil, not the crop above it.
pub fn irrigated_farmland_at(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  soil : @schema.BlockPos,
) -> Bool {
  let { x, y, z } = soil
  get_block_id(chunk_map, size, x, y, z) is Some(id) &&
  @block.is_farmland(id) &&
  (is_water_at(chunk_map, size, x - 1, y, z) ||
    is_water_at(chunk_map, size, x + 1, y, z) ||
    is_water_at(chunk_map, size, x, y, z - 1) ||
    is_water_at(chunk_map, size, x, y, z + 1))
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
