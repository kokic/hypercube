///|
/// Check if a block placement collides with the player AABB.
pub fn can_place_block(
  internal_id : UInt32,
  player_pos : Array[Double],
  entity_height : Double,
  entity_radius : Double,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Bool {
  @block.can_place_block(
    internal_id, player_pos, entity_height, entity_radius, wx, wy, wz,
  )
}
