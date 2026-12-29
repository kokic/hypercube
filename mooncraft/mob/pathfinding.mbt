///|
#derive(Eq)
priv struct PathNode {
  wx : Int32
  wy : Int32
  wz : Int32
}

///|
fn is_solid_floor(internal_id : UInt32) -> Bool {
  guard internal_id != @schema.AIR_ID else { false }
  @block.lookup_by_internal_id(internal_id).map_or(false, fn(block) {
    guard !block.is_water() else { false }
    match block.shape {
      @block.Shape::Air => false
      _ => true
    }
  })
}

///|
fn is_passable(internal_id : UInt32) -> Bool {
  guard internal_id == @schema.AIR_ID else {
    @block.lookup_by_internal_id(internal_id).map_or(false, fn(block) {
      block.is_water()
    })
  }
  true
}

///|
fn has_headroom(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  wx : Int32,
  feet_y : Int32,
  wz : Int32,
  height : Int32,
) -> Bool {
  for dy in 1..<height {
    let block = @level.get_block_id(chunk_map, size, wx, feet_y + dy, wz)
    guard block.map_or(false, is_passable) else { return false }
  }
  true
}

///|
fn is_walkable(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  height : Int32,
) -> Bool {
  let floor = @level.get_block_id(chunk_map, size, wx, wy - 1, wz)
  let feet = @level.get_block_id(chunk_map, size, wx, wy, wz)
  floor.map_or(false, is_solid_floor) &&
  feet.map_or(false, is_passable) &&
  has_headroom(chunk_map, size, wx, wy, wz, height)
}

///|
fn pos_key(wx : Int32, wy : Int32, wz : Int32) -> String {
  "\{wx},\{wy},\{wz}"
}
