///|
/// Only called after preflight has resolved structures and occupied containers.
/// A canvas reset can also discard overrides in non-resident columns.
fn ChunkRuntime::commit_block_id(self : ChunkRuntime, write : BlockWrite) -> Bool {
  let { x, y, z, id, } = write
  let address = @level.BlockAddress::new(self.chunk_size, x, y, z)
  guard self.chunk_map.get(address.chunk_key()) is Some(data) else { false }
  let index = address.index(self.chunk_size)
  guard data[index] != id else { false }
  data[index] = id
  @ffi.notify_block_changed(x, y, z, id)
  true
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
  self.apply_block_writes([{ x, y, z, id, }]) is Ok(_)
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
  Door(DoorEditError)
  UnsupportedLantern
  UnsupportedLadder
  UnsupportedWheat
}

///|
pub const WHEAT_SUPPORT_HINT : String = "Wheat needs farmland underneath"

///|
pub const LADDER_SUPPORT_HINT : String = "A ladder needs a full wall face behind it"

///|
pub const LANTERN_SUPPORT_HINT : String = "A lantern needs a full supporting face on the floor or ceiling"

///|
pub const OCCUPIED_CONTAINER_HINT : String = "Empty the container first and let hot furnaces cool down"

///|
pub fn ChunkRuntime::apply_block_writes(
  self : ChunkRuntime,
  writes : Array[BlockWrite],
  replace_canvas~ : Bool = false,
) -> Result[Unit, BlockEditError] {
  let reset = replace_canvas && (self.world.kind is Design)
  let structures = StructureWrites::{
    halves: Map([]),
    attachments: Map([]),
    supports: Map([]),
  }
  self.commit_block_writes(writes, Some(structures), reset~)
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
  reset~ : Bool = false,
) -> Result[Unit, BlockEditError] {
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
    if structures is Some(plan) && plan.record(self, write, current, reset) is Err(error) {
      return Err(error)
    }
  }
  guard removed.is_empty() else { return Err(OccupiedContainer) }
  if structures is Some(plan) && plan.resolve(self, writes, reset) is Err(error) {
    return Err(error)
  }
  if reset {
    self.reset_design_canvas()
  }
  for write in writes {
    if self.commit_block_id(write) {
      self.mark_block_changed(write.x, write.y, write.z)
    }
  }
  Ok(())
}

///|
fn ChunkRuntime::record_block_delta(
  self : ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
  id : UInt32,
) -> Unit {
  let name = @block.lookup_by_internal_id(id)
    .map(b => b.name)
    .unwrap_or(@schema.AIR_NAME)
  self.edits.record(self.chunk_size, @level.BlockDelta::new(x, y, z, name))
}

///|
/// Restore one persisted voxel override and apply it immediately when its
/// chunk is already resident.
pub fn ChunkRuntime::load_block_delta(
  self : ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
  id : String,
) -> Unit {
  let delta = @level.BlockDelta::new(x, y, z, id)
  self.edits.record(self.chunk_size, delta)
  guard override_address(self.world, self.chunk_size, delta) is Some(address) &&
    self.chunk_map.get(address.chunk_key()) is Some(data) else {
    ()
  }
  data[address.index(self.chunk_size)] = @block.name_to_internal_id(id)
  self.mark_block_changed(x, y, z)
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
      } else if self.commit_block_id({ x, y, z, id: @schema.AIR_ID }) {
        ignore(self.lighting.light_cache.update_block(x, y, z, @schema.AIR_ID))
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
/// Record a voxel mutation already applied to `chunk_map`, invalidating every
/// section that can expose a changed face and the affected lighting region.
fn ChunkRuntime::mark_block_changed(
  self : ChunkRuntime,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Unit {
  self.edit_revision += 1
  for
    offset in [
      (0, 0, 0),
      (-1, 0, 0),
      (1, 0, 0),
      (0, -1, 0),
      (0, 1, 0),
      (0, 0, -1),
      (0, 0, 1),
    ] {
    let (dx, dy, dz) = offset
    self.mark_section_by_world(wx + dx, wy + dy, wz + dz)
  }
  let key = chunk_key_by_world(self.chunk_size, wx, wy, wz)
  let column_key = chunk_column_key_by_world(self.chunk_size, wx, wz)
  if self.streaming.loaded_columns.contains(column_key) {
    self.lighting.dirty_lights[key] = true
  }
  guard @level.get_block_id(self.chunk_map, self.chunk_size, wx, wy, wz)
    is Some(id) else {
    ()
  }
  if self.lighting.light_cache.update_block(wx, wy, wz, id) {
    let (cx, _, cz) = @level.chunk_xyz_by_chunk_key(key)
    for cy in self.chunk_min_y..<=self.chunk_max_y {
      self.lighting.dirty_lights[@level.chunk_key_by_chunk_xyz(cx, cy, cz)] = true
    }
  }
  self.record_block_delta(wx, wy, wz, id)
}
