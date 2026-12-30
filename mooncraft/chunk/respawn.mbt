///|
/// Leave room for streamed columns and their generation halo after respawning.
pub fn can_stream_spawn(pos : @schema.BlockPos) -> Bool {
  let margin = (MAX_RENDER_DISTANCE + 2) * @level.CHUNK_X_SIZE
  let min = @int.MIN_VALUE + margin
  let max = @int.MAX_VALUE - margin
  pos.x >= min && pos.x <= max && pos.z >= min && pos.z <= max
}

///|
/// Only expand beyond the original spawn column if edits or hazards have
/// removed its safe surface. Never sweep the distance from the death site.
fn ChunkRuntime::world_landing(
  self : ChunkRuntime,
  player : @player.PlayerRuntime,
) -> @player.SpawnLanding? {
  let origin_x = player.spawn_position[0].floor().to_int()
  let origin_z = player.spawn_position[2].floor().to_int()
  // Search as far as the surrounding 3×3 chunk columns permit, without
  // synchronously generating a fourth row of terrain in a flooded world.
  let radius = self.chunk_size + self.chunk_size / 2 - 1
  for ring in 0..<=radius {
    for dx in -ring..<=ring {
      for dz in -ring..<=ring {
        guard dx.abs() == ring || dz.abs() == ring else { continue }
        let x = origin_x + dx
        let z = origin_z + dz
        self.prepare_collision_columns(
          x.to_double() + 0.5, z.to_double() + 0.5, player.entity_radius,
        )
        if player.world_landing(x, z, self.chunk_min_y, self.chunk_max_y) is Some(site) {
          return Some(site)
        }
      }
    }
  }
  None
}

///|
/// A fence or pane touching a landing can connect across the column edge.
pub fn ChunkRuntime::prepare_landing(
  self : ChunkRuntime,
  player : @player.PlayerRuntime,
  pos : @schema.BlockPos,
) -> Bool {
  guard can_stream_spawn(pos) && self.world.contains_y(pos.y) else { false }
  self.prepare_collision_columns(
    pos.x.to_double() + 0.5,
    pos.z.to_double() + 0.5,
    (player.entity_radius + 1.0).max(@player.SKIFF_RADIUS),
  )
  true
}

///|
pub fn ChunkRuntime::respawn_player(
  self : ChunkRuntime,
  player : @player.PlayerRuntime,
) -> Result[String, String] {
  let camp = player.camp_spawn()
  fn prepare(pos : @schema.BlockPos) -> Bool {
    self.prepare_landing(player, pos)
  }
  if camp is Some(pos) && prepare(pos) &&
    player.camp_landing(self.world, pos, prepare_side=prepare) is Some(site) {
    player.respawn(site)
    return Ok("Respawned at camp")
  }
  guard self.world_landing(player) is Some(site) else {
    return Err("No safe ground near world spawn")
  }
  player.respawn(site)
  if camp is Some(_) {
    player.set_camp_spawn(None)
    Ok("Cot missing or unsafe. Returned to world spawn")
  } else {
    Ok("Respawned")
  }
}
