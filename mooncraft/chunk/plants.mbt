///|
/// The saved world clock and root positions determine growth windows.
/// Missing a window leaves the plant at its current stage.
pub fn ChunkRuntime::grow_plants(
  self : ChunkRuntime,
  previous_tick : Int32,
  player : @player.PlayerRuntime,
) -> Unit {
  let second = self.world.day_ticks().to_int() / @level.TICKS_PER_SECOND
  guard previous_tick / @level.TICKS_PER_SECOND != second &&
    !(self.world.kind is Design) else {
    return
  }
  let phases = self.edits.growing
  let due = phases[second % phases.length()]
  // Committing a growth step also updates the growth index.
  for plant in due.values().to_array() {
    let { pos, block, growth } = plant
    let { x, y, z } = pos
    let soil = @schema.BlockPos(x, y - 1, z)
    guard self.world.contains_y(soil.y) &&
      @level.get_block_id(self.chunk_map, self.chunk_size, x, y, z) ==
      Some(block.internal_id()) else { continue }
    let can_grow = match growth {
      Sapling(_) | Berry =>
        @level.get_block_id(self.chunk_map, self.chunk_size, x, soil.y, z)
        is Some(id) && @block.is_plant_soil(id)
      Wheat => @level.irrigated_farmland_at(self.chunk_map, self.chunk_size, soil)
    }
    guard can_grow else { continue }
    match growth {
      Sapling(species) => self.grow_sapling(pos, self.world.tree(species, soil), player)
      Berry | Wheat =>
        ignore(self.set_block(x, y, z, block.internal_id(state=block.state + 1)))
    }
  }
}

///|
fn ChunkRuntime::grow_sapling(
  self : ChunkRuntime,
  root : @schema.BlockPos,
  tree : @level.Tree,
  player : @player.PlayerRuntime,
) -> Unit {
  let writes : Array[BlockWrite] = []
  for cell in tree.blocks {
    let { x, y, z, id } = cell
    guard (x == root.x && y == root.y && z == root.z) ||
      @level.get_block_id(self.chunk_map, self.chunk_size, x, y, z) ==
      Some(@schema.AIR_ID) else { return }
    writes.push({ x, y, z, id, })
  }
  // Check world bounds, containers and player collision for the whole tree
  // before replacing the sapling. A blocked root stays due next cycle.
  ignore(self.apply_block_writes(writes, player))
}
