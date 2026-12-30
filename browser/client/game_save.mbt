///|
/// Encode the current world/player/inventory into an explicit save payload.
fn GameRuntime::save_snapshot(self : GameRuntime, saved_at : Double) -> String {
  @save.SavePayload::new(
    saved_at,
    self.world.seed(),
    self.world.world_type(),
    self.world.height(),
    self.world.clock_snapshot(),
    self.player_runtime.position(),
    self.player_runtime.yaw(),
    self.player_runtime.pitch(),
    self.player_runtime.velocity_y(),
    self.player_runtime.vitals(),
    self.player_runtime.camp_spawn(),
    self.player_runtime.inventory_snapshot(),
    self.chunk_runtime.block_deltas(),
    self.mob_runtime.save_entities(),
    self.dropped_items,
    self.chunk_runtime.container_inventories(),
  ).encode()
}

///|
/// The player was constructed with the saved inventory and game mode.
fn GameRuntime::load_save(
  self : GameRuntime,
  payload : @save.SavePayload,
) -> Unit {
  self.world.restore_clock(payload.world.clock)
  let saved_player = payload.player()
  let player = self.player_runtime.restore(
    saved_player.position(),
    saved_player.yaw(),
    saved_player.pitch(),
    vitals=Some(saved_player.vitals()),
    velocity_y=saved_player.velocity_y(),
  )
  self.player_runtime.set_camp_spawn(saved_player.camp_spawn())
  for delta in payload.block_deltas() {
    self.chunk_runtime.load_block_delta(delta.x, delta.y, delta.z, delta.id)
  }
  for contents in payload.container_inventories() {
    self.chunk_runtime.store_container(contents)
  }
  self.chunk_runtime.prepare_collision_columns(
    player.position[0], player.position[2], player.entity_radius,
  )
  // Equipment is saved, not the ride. A swimmer may need input immediately.
  if !player.dead && player.game_mode != "spectator" &&
    self.player_runtime.inventory_snapshot().held_item() is Some(item) &&
    item.is_skiff() &&
    @level.is_water_at(
      self.chunk_runtime.chunk_map(),
      self.chunk_runtime.chunk_size,
      player.position[0].floor().to_int(),
      player.position[1].floor().to_int(),
      player.position[2].floor().to_int(),
    ) {
    self.interaction_hint = Some("Hold Space to swim. Right-click water to board")
  }
  self.mob_runtime.restore_entities(payload.entities())
  self.dropped_items = payload.dropped_items()
}
