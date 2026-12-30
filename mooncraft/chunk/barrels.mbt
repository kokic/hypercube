///|
pub fn ChunkRuntime::has_barrel_items(
  self : ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  self.edits.barrels.contains(block_edit_key(x, y, z))
}

///|
/// Only a loaded barrel can be opened. An empty barrel needs no stored entry.
pub fn ChunkRuntime::barrel_inventory(
  self : ChunkRuntime,
  pos : @schema.BlockPos,
) -> @player.BarrelInventory? {
  guard self.world.can_edit_block(pos.x, pos.y, pos.z) &&
    @level.get_block_id(self.chunk_map, self.chunk_size, pos.x, pos.y, pos.z)
    is Some(id) &&
    @block.lookup_by_internal_id(id) is Some({ name: "barrel", .. }) else {
    None
  }
  let key = block_edit_key(pos.x, pos.y, pos.z)
  match self.edits.barrels.get(key) {
    Some(barrel) => Some(barrel)
    None => Some(@player.BarrelInventory::empty(pos))
  }
}

///|
pub fn ChunkRuntime::interact_barrel(
  self : ChunkRuntime,
  pos : @schema.BlockPos,
  player : @player.PlayerRuntime,
  index : @player.BarrelIndex,
  action : @player.StorageAction,
) -> Unit {
  guard self.barrel_inventory(pos) is Some(barrel) &&
    player.interact_barrel(barrel, index, action) is Some(updated) else {
    return
  }
  self.store_barrel(updated)
}

///|
/// Restoring persisted contents cannot depend on the column being resident.
pub fn ChunkRuntime::store_barrel(
  self : ChunkRuntime,
  barrel : @player.BarrelInventory,
) -> Unit {
  let pos = barrel.pos
  let key = block_edit_key(pos.x, pos.y, pos.z)
  if barrel.slots().all(slot => slot is None) {
    self.edits.barrels.remove(key)
  } else {
    self.edits.barrels[key] = barrel
  }
}

///|
pub fn ChunkRuntime::barrel_inventories(
  self : ChunkRuntime,
) -> Array[@player.BarrelInventory] {
  self.edits.barrels.values().to_array()
}
