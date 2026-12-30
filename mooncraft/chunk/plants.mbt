///|
/// The saved world clock and root positions determine growth windows.
/// Missing a window leaves the plant at its current stage.
pub fn ChunkRuntime::grow_plants(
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
  let phases = self.edits.growing
  let due = phases[second % phases.length()]
  guard !due.is_empty() else { return }
  let position = Array::from_fixed_array(player_pos)
  // set_block also updates the growth index.
  for plant in due.values().to_array() {
    match plant {
      Oak(root) =>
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
      Staged({ x, y, z, }, block, site) => {
        guard self.world.contains_y(y - 1) &&
          @level.get_block_id(self.chunk_map, self.chunk_size, x, y, z) ==
          Some(block.internal_id()) else { continue }
        let can_grow = match site {
          Soil =>
            @level.get_block_id(self.chunk_map, self.chunk_size, x, y - 1, z)
            is Some(soil) && @block.is_plant_soil(soil)
          IrrigatedFarmland =>
            @level.irrigated_farmland_at(
              self.chunk_map, self.chunk_size, @schema.BlockPos(x, y - 1, z),
            )
        }
        guard can_grow else { continue }
        ignore(self.set_block(x, y, z, block.internal_id(state=block.state + 1)))
      }
    }
  }
}
