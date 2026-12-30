///|
/// The hinge can be across the streaming boundary even when the panel
/// is still within reach. Resolve its wall before checking the final bounds.
pub fn ChunkRuntime::toggle_panel(
  self : ChunkRuntime,
  pos : @schema.BlockPos,
  toggle : @block.PanelToggle,
  actor : @level.BlockInteraction,
) -> Bool {
  let { x, y, z } = pos
  guard @level.get_block_id(self.chunk_map, self.chunk_size, x, y, z) ==
    Some(toggle.current.internal_id()) else { return false }
  if toggle.current.attachment() is Some(fixture) {
    let wall = fixture.support(pos)
    let address = @level.BlockAddress::new(self.chunk_size, wall.x, wall.y, wall.z)
    ignore(self.ensure_column(address.cx, address.cz))
  }
  guard actor.fits(toggle.next, x, y, z) else { return false }
  self.set_block(x, y, z, toggle.next)
}

///|
pub(all) enum DoorEdit {
  Install(@level.BlockInteraction)
  Toggle(@level.BlockInteraction)
}

///|
/// Only a matched pair can be operated on. In particular a missing chunk or
/// a different neighbour must never turn a door click into a free block edit.
pub fn ChunkRuntime::edit_door(
  self : ChunkRuntime,
  pos : @schema.BlockPos,
  door : @block.DoorPair,
  edit : DoorEdit,
) -> Bool {
  let { x, z, .. } = pos
  let y = if door.is_upper { pos.y - 1 } else { pos.y }
  fn at(row : Int32) -> UInt32? {
    guard self.world.contains_y(row) else { None }
    @level.get_block_id(self.chunk_map, self.chunk_size, x, row, z)
  }

  let actor = match edit {
    Install(actor) => {
      guard !door.is_upper && at(y) == Some(@schema.AIR_ID) &&
        at(y + 1) == Some(@schema.AIR_ID) else { return false }
      actor
    }
    Toggle(actor) => {
      guard at(y) == Some(door.lower) && at(y + 1) == Some(door.upper) else {
        return false
      }
      actor
    }
  }
  guard at(y - 1) is Some(support) && @block.has_full_face(support, PosY) else {
    return false
  }
  let next = if edit is Toggle(_) { door.toggled() } else { door }
  guard actor.fits(next.lower, x, y, z) && actor.fits(next.upper, x, y + 1, z) else {
    return false
  }
  self.commit_block_writes([
    { x, y, z, id: next.lower },
    { x, y: y + 1, z, id: next.upper },
  ], None) is Ok(_)
}
