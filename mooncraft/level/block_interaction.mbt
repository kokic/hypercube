///|
/// World and actor context shared by every action in an interaction batch.
struct BlockInteraction {
  world : World
  chunk_map : @hashmap.HashMap[String, Array[UInt32]]
  size : Int32
  has_container_contents : (Int32, Int32, Int32) -> Bool
  player_pos : Array[Double]
  entity_height : Double
  entity_radius : Double
}

///|
pub fn BlockInteraction::new(
  world : World,
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  has_container_contents : (Int32, Int32, Int32) -> Bool,
  player_pos~ : Array[Double] = [],
  entity_height~ : Double = 0,
  entity_radius~ : Double = 0,
) -> BlockInteraction {
  {
    world,
    chunk_map,
    size,
    has_container_contents,
    player_pos,
    entity_height,
    entity_radius,
  }
}

///|
fn BlockInteraction::block_at(
  self : BlockInteraction,
  pos : @schema.BlockPos,
) -> UInt32? {
  guard self.world.contains_y(pos.y) else { None }
  get_block_id(self.chunk_map, self.size, pos.x, pos.y, pos.z)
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
fn is_replaceable(id : UInt32) -> Bool {
  id == @schema.AIR_ID ||
  @block.lookup_by_internal_id(id).map_or(false, block => {
    block.shape is @block.Shape::Liquid
  })
}
