///|
/// Only the saved world clock and root positions determine when a tree can
/// grow. A missed window (unloaded, obstructed) leaves the sapling intact.
pub fn ChunkRuntime::grow_saplings(
  self : ChunkRuntime,
  previous_tick : Int32,
  player_pos : FixedArray[Double],
  entity_height : Double,
  entity_radius : Double,
) -> Unit {
  let second = self.world.day_ticks().to_int() / @level.TICKS_PER_SECOND
  guard previous_tick / @level.TICKS_PER_SECOND != second &&
    !(self.world.kind is Design) else {
    return
  }
  let phases = self.edits.saplings
  let due = phases[second % phases.length()]
  guard !due.is_empty() else { return }
  let position = Array::from_fixed_array(player_pos)
  // Committing a trunk removes the root from this same index.
  for root in due.values().to_array() {
    @level.grow_oak_sapling(
      self.world,
      self.chunk_map,
      self.chunk_size,
      root,
      position,
      entity_height,
      entity_radius,
      (x, y, z, id) => ignore(self.set_block(x, y, z, id)),
    )
  }
}
