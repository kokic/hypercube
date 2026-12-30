///|
/// Encode the current world/player/inventory into an explicit save payload.
fn GameRuntime::save_snapshot(self : GameRuntime, saved_at : Double) -> String? {
  let player = self.player_runtime
  guard !player.is_boating() || player.can_resume_skiff() else { return None }
  let payload = @save.SavePayload::new(
    saved_at,
    self.world.seed(),
    self.world.world_type(),
    self.world.height(),
    self.world.clock_snapshot(),
    player,
    self.chunk_runtime.block_deltas(),
    self.mob_runtime.save_entities(),
    self.dropped_items,
    self.chunk_runtime.container_inventories(),
  )
  Some(payload.encode())
}

///|
/// The player was constructed with the saved inventory and game mode.
fn GameRuntime::load_save(
  self : GameRuntime,
  payload : @save.SavePayload,
) -> Bool {
  self.world.restore_clock(payload.world.clock)
  for delta in payload.block_deltas() {
    self.chunk_runtime.load_block_delta(delta)
  }
  for contents in payload.container_inventories() {
    self.chunk_runtime.store_container(contents)
  }
  let saved = payload.player()
  let pos = saved.position()
  let boating = saved.is_boating()
  let radius = if boating {
    @player.SKIFF_RADIUS
  } else {
    // A connected block over the player's head can depend on the next column.
    self.player_runtime.entity_radius + 1.0
  }
  self.chunk_runtime.prepare_collision_columns(pos[0], pos[2], radius)
  let structure_air = self.world.take_structure_air()
  guard self.player_runtime.restore(
    self.world,
    pos,
    saved.yaw(),
    saved.pitch(),
    saved.vitals(),
    saved.velocity_y(),
    boating~,
    filled_air=(x, y, z) =>
      structure_air(x, y, z) && !self.chunk_runtime.has_block_edit(x, y, z),
    prepare=site => self.chunk_runtime.prepare_landing(self.player_runtime, site),
  ) else { return false }
  self.player_runtime.set_camp_spawn(saved.camp_spawn())
  self.mob_runtime.restore_entities(payload.entities())
  self.dropped_items = payload.dropped_items()
  true
}
