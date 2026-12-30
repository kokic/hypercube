///|
pub fn PlayerRuntime::interaction(
  self : PlayerRuntime,
  world : @level.World,
) -> @level.BlockInteraction {
  @level.BlockInteraction::new(
    world,
    self.chunk_map,
    self.chunk_size,
    player_pos=self.position,
    entity_height=self.entity_height,
    entity_radius=self.entity_radius,
  )
}
