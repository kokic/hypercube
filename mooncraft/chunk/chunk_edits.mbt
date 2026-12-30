///|
/// Only called after preflight has resolved structures and occupied containers.
/// A canvas reset can also discard overrides in non-resident columns.
fn ChunkRuntime::commit_block_id(
  self : ChunkRuntime,
  write : BlockWrite,
) -> @level.BlockAddress? {
  let { x, y, z, id, } = write
  let address = @level.BlockAddress::new(self.chunk_size, x, y, z)
  guard self.chunk_map.get(address.chunk_key()) is Some(data) else { None }
  let index = address.index(self.chunk_size)
  guard data[index] != id else { None }
  data[index] = id
  @ffi.notify_block_changed(x, y, z, id)
  Some(address)
}

///|
/// Successful no-ops do not invalidate lighting, meshes or the save.
pub fn ChunkRuntime::set_block(
  self : ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
  id : UInt32,
) -> Bool {
  self.commit_block_writes([{ x, y, z, id, }], Some(StructureWrites::new())) is Ok(_)
}

///|
pub(all) struct BlockWrite {
  x : Int32
  y : Int32
  z : Int32
  id : @schema.InternalID
}

///|
pub(all) enum BlockEditError {
  OutsideWorld
  Unloaded
  OccupiedContainer
  Obstructed(@block.Shape)
  Door(DoorEditError)
  UnsupportedLantern
  UnsupportedTorch
  UnsupportedWallMount
  UnsupportedWheat
}

///|
pub const WHEAT_SUPPORT_HINT : String = "Wheat needs farmland underneath"

///|
pub const TORCH_SUPPORT_HINT : String = "A torch needs support underneath or on the wall behind it"

///|
pub const WALL_MOUNT_SUPPORT_HINT : String = "Attach ladders and trapdoors to a full wall face"

///|
pub const LANTERN_SUPPORT_HINT : String = "A lantern needs a full supporting face on the floor or ceiling"

///|
pub const OCCUPIED_CONTAINER_HINT : String = "Empty the container first and let hot furnaces cool down"

///|
fn StructureWrites::new() -> StructureWrites {
  { halves: Map([]), attachments: Map([]), supports: Map([]) }
}

///|
pub fn ChunkRuntime::apply_block_writes(
  self : ChunkRuntime,
  writes : Array[BlockWrite],
  player : @player.PlayerRuntime,
  replace_canvas~ : Bool = false,
) -> Result[Unit, BlockEditError] {
  self.commit_block_writes(
    writes,
    Some(StructureWrites::new()),
    player~,
    reset=replace_canvas && (self.world.kind is Design),
  )
}

///|
/// Door interactions and breaking have already resolved all dependent cells.
/// Placements and region edits resolve them from the entire incoming batch.
/// A canvas replacement also removes edits in evicted columns, so every
/// occupied container must be explicitly preserved at its original position.
fn ChunkRuntime::commit_block_writes(
  self : ChunkRuntime,
  writes : Array[BlockWrite],
  structures : StructureWrites?,
  player? : @player.PlayerRuntime,
  reset~ : Bool = false,
) -> Result[Unit, BlockEditError] {
  let actor = player.map(p => p.interaction(self.world))
  let camp = player.bind(p => p.camp_spawn())
  let mut removes_camp = false
  let nearby = Map([])
  let removed = if reset { self.edits.containers.copy() } else { Map([]) }
  for write in writes {
    let { x, y, z, id, } = write
    guard self.world.can_edit_block(x, y, z) else { return Err(OutsideWorld) }
    guard @level.get_block_id(self.chunk_map, self.chunk_size, x, y, z)
      is Some(current) else {
      return Err(Unloaded)
    }
    if self.has_container_contents(x, y, z) {
      guard current == id else { return Err(OccupiedContainer) }
      if reset {
        removed.remove(block_edit_key(x, y, z))
      }
    }
    // A structure can write one cell repeatedly. Only the final block
    // replaces the original cot; changing its facing preserves the binding.
    if camp is Some(pos) && x == pos.x && y == pos.y && z == pos.z {
      removes_camp = @block.is_camp_cot(current) && !@block.is_camp_cot(id)
    }
    if actor is Some(body) && body.near_body(x, y, z) {
      nearby[(x, y, z)] = id
    }
    if structures is Some(plan) && plan.record(self, write, current, reset) is Err(error) {
      return Err(error)
    }
  }
  guard removed.is_empty() else { return Err(OccupiedContainer) }
  if structures is Some(plan) && plan.resolve(self, writes, reset) is Err(error) {
    return Err(error)
  }
  if actor is Some(body) && body.obstruction(nearby, reset~) is Some(shape) {
    return Err(Obstructed(shape))
  }
  if reset {
    self.reset_design_canvas()
  }
  for write in writes {
    if self.commit_block_id(write) is Some(address) {
      self.edits.record(self.chunk_size, write.to_delta())
      self.mark_block_changed(write, address)
    }
  }
  if removes_camp && player is Some(owner) {
    owner.set_camp_spawn(None)
  }
  Ok(())
}

///|
fn BlockWrite::to_delta(self : BlockWrite) -> @level.BlockDelta {
  let name = @block.lookup_by_internal_id(self.id)
    .map(b => b.name)
    .unwrap_or(@schema.AIR_NAME)
  @level.BlockDelta::new(self.x, self.y, self.z, name)
}

///|
/// Restore one persisted voxel override and apply it immediately when its
/// chunk is already resident.
pub fn ChunkRuntime::load_block_delta(
  self : ChunkRuntime,
  delta : @level.BlockDelta,
) -> Unit {
  self.edits.record(self.chunk_size, delta)
  guard override_address(self.world, self.chunk_size, delta) is Some(address) &&
    self.chunk_map.get(address.chunk_key()) is Some(data) else {
    ()
  }
  let { x, y, z, .. } = delta
  let id = @block.name_to_internal_id(delta.id)
  data[address.index(self.chunk_size)] = id
  self.mark_block_changed({ x, y, z, id, }, address)
}

///|
pub fn ChunkRuntime::block_deltas(
  self : ChunkRuntime,
) -> Array[@level.BlockDelta] {
  self.edits.snapshot()
}

///|
/// Above the design floor every block is an override. Keep the occupied
/// containers and their overrides together; writing the same block is a no-op.
fn ChunkRuntime::reset_design_canvas(self : ChunkRuntime) -> Unit {
  let canvas = BlockEdits::new()
  for changes in self.edits.chunks.values() {
    for delta in changes.values() {
      let { x, y, z, .. } = delta
      if self.has_container_contents(x, y, z) {
        canvas.record(self.chunk_size, delta)
      } else if self.commit_block_id({ x, y, z, id: @schema.AIR_ID }) is Some(_) {
        ignore(self.update_block_light(x, y, z, @schema.AIR_ID))
      }
    }
  }
  self.edits = {
    ..canvas,
    containers: self.edits.containers,
    active_furnaces: self.edits.active_furnaces,
  }
  self.edit_revision += 1
  self.invalidate_loaded_sections()
}

///|
/// Both edits and replay invalidate the live world, but only edits create deltas.
fn ChunkRuntime::mark_block_changed(
  self : ChunkRuntime,
  write : BlockWrite,
  address : @level.BlockAddress,
) -> Unit {
  let { x, y, z, id, } = write
  self.edit_revision += 1
  // A stacked connection's cap also depends on the horizontal neighbors of
  // the next row. Visit each affected section only once.
  fn crosses(coord : Int32, step : Int32) -> Bool {
    let next = coord % self.section_size + step
    next < 0 || next >= self.section_size
  }
  for dy in [-1, 0, 1] {
    guard dy == 0 || crosses(address.y, dy) else { continue }
    self.mark_section_by_world(x, y + dy, z)
    for step in [-1, 1] {
      if crosses(address.x, step) {
        self.mark_section_by_world(x + step, y + dy, z)
      }
      if crosses(address.z, step) {
        self.mark_section_by_world(x, y + dy, z + step)
      }
    }
  }
  if self.streaming.loaded_columns.contains(address.column_key()) {
    self.lighting.dirty_lights[address.chunk_key()] = true
  }
  if self.update_block_light(x, y, z, id) {
    let { cx, cz, .. } = address
    for cy in self.chunk_min_y..<=self.chunk_max_y {
      self.lighting.dirty_lights[@level.chunk_key_by_chunk_xyz(cx, cy, cz)] = true
    }
  }
}
