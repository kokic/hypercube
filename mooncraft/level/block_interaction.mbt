///|
/// World and actor context shared by every action in an interaction batch.
struct BlockInteraction {
  world : World
  chunk_map : @hashmap.HashMap[String, Array[UInt32]]
  size : Int32
  has_barrel_items : (Int32, Int32, Int32) -> Bool
  player_pos : Array[Double]
  entity_height : Double
  entity_radius : Double
}

///|
pub fn BlockInteraction::new(
  world : World,
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  has_barrel_items : (Int32, Int32, Int32) -> Bool,
  player_pos~ : Array[Double] = [],
  entity_height~ : Double = 0,
  entity_radius~ : Double = 0,
) -> BlockInteraction {
  {
    world,
    chunk_map,
    size,
    has_barrel_items,
    player_pos,
    entity_height,
    entity_radius,
  }
}

///|
fn BlockInteraction::block_at(
  self : BlockInteraction,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> UInt32? {
  guard self.world.contains_y(wy) else { None }
  get_block_id(self.chunk_map, self.size, wx, wy, wz)
}

///|
fn BlockInteraction::set_block(
  self : BlockInteraction,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  id : UInt32,
) -> Array[String] {
  self.set_block_id(wx, wy, wz, id).unwrap_or([])
}

///|
pub fn BlockInteraction::fits(
  self : BlockInteraction,
  id : @schema.InternalID,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  @block.can_place_block(id, self.player_pos, self.entity_height, self.entity_radius, x, y, z)
}

///|
fn BlockInteraction::is_air_at(
  self : BlockInteraction,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Bool {
  self.block_at(wx, wy, wz).map_or(false, id => id == @schema.AIR_ID)
}

///|
fn is_replaceable(id : UInt32) -> Bool {
  id == @schema.AIR_ID ||
  @block.lookup_by_internal_id(id).map_or(false, block => {
    block.shape is @block.Shape::Liquid
  })
}
