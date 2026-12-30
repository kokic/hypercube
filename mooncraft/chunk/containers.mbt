///|
pub fn ChunkRuntime::has_container_contents(
  self : ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  self.stored_container(x, y, z) is Some(_)
}

///|
pub fn ChunkRuntime::stored_container(
  self : ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
) -> @player.ContainerInventory? {
  guard !self.edits.containers.is_empty() else { None }
  self.edits.containers.get(block_edit_key(x, y, z))
}

///|
/// Only loaded blocks can be opened. Occupied containers cannot be replaced
/// until emptied, so their stored inventory already identifies the block.
pub fn ChunkRuntime::container_inventory(
  self : ChunkRuntime,
  pos : @schema.BlockPos,
) -> @player.ContainerInventory? {
  guard self.world.can_edit_block(pos.x, pos.y, pos.z) &&
    @level.get_block_id(self.chunk_map, self.chunk_size, pos.x, pos.y, pos.z)
    is Some(id) else { None }
  if self.stored_container(pos.x, pos.y, pos.z) is Some(contents) {
    return Some(contents)
  }
  match @block.lookup_by_internal_id(id).bind(@block.Block::container_kind) {
    Some(Barrel) => Some(Barrel(@player.BarrelInventory::empty(pos)))
    Some(Furnace) => Some(Furnace(@player.FurnaceInventory::empty(pos)))
    None => None
  }
}

///|
fn BlockEdits::lit_furnaces(self : BlockEdits) -> Iter[@player.FurnaceInventory] {
  self.active_furnaces.iter().filter_map(key => {
    guard self.containers.get(key) is Some(Furnace(furnace)) &&
      furnace.is_lit() else { None }
    Some(furnace)
  })
}

///|
/// The lit variant has the same opacity and geometry. Only the owning
/// section needs new faces; light propagation recolors its neighbors.
fn ChunkRuntime::refresh_furnace_render(
  self : ChunkRuntime,
  furnace : @player.FurnaceInventory,
) -> Unit {
  let { x, y, z } = furnace.pos
  let address = @level.BlockAddress::new(self.chunk_size, x, y, z)
  let key = address.chunk_key()
  guard self.chunk_map.get(key) is Some(data) else { () }
  let cold = data[address.index(self.chunk_size)]
  let id = if furnace.is_lit() { @block.lit_furnace_render_id(cold) } else { cold }
  ignore(self.lighting.light_cache.update_block(self.chunk_map, x, y, z, id))
  self.lighting.dirty_lights[key] = true
  self.mark_section_by_world(x, y, z)
}

///|
/// Transfers and save restoration wake a furnace. Its next step decides
/// whether it has work, without duplicating recipe rules in the scheduler.
pub fn ChunkRuntime::store_container(
  self : ChunkRuntime,
  contents : @player.ContainerInventory,
) -> Unit {
  let { x, y, z } = contents.pos()
  let key = block_edit_key(x, y, z)
  if contents is Furnace(furnace) {
    let was_lit = self.edits.containers.get(key) is Some(Furnace(previous)) &&
      previous.is_lit()
    if was_lit != furnace.is_lit() {
      self.refresh_furnace_render(furnace)
    }
  }
  if contents.is_empty() {
    self.edits.containers.remove(key)
    self.edits.active_furnaces.remove(key)
  } else {
    self.edits.containers[key] = contents
    if contents is Furnace(_) {
      self.edits.active_furnaces.insert(key)
    }
  }
}

///|
pub fn ChunkRuntime::container_inventories(
  self : ChunkRuntime,
) -> Iter[@player.ContainerInventory] {
  self.edits.containers.values()
}

///|
/// Simulation time, not column residency, governs processing. Only ignition
/// and cooling affect rendering; neither is a voxel edit.
pub fn ChunkRuntime::advance_furnaces(
  self : ChunkRuntime,
  previous_tick : Int32,
) -> Unit {
  let edits = self.edits
  guard !edits.active_furnaces.is_empty() else { return }
  let now = self.world.day_ticks().to_int()
  guard now != previous_tick else { return }
  let elapsed = (now - previous_tick + @level.DAY_TICKS) % @level.DAY_TICKS
  edits.active_furnaces.retain(key => {
    guard edits.containers.get(key) is Some(Furnace(furnace)) &&
      furnace.advance(elapsed) is Some(next) else { false }
    if furnace.is_lit() != next.is_lit() {
      self.refresh_furnace_render(next)
    }
    if next.is_empty() {
      edits.containers.remove(key)
      false
    } else {
      edits.containers[key] = Furnace(next)
      true
    }
  })
}
