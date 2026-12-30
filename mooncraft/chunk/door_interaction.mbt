///|
pub(all) enum DoorEdit {
  Install(@level.BlockInteraction)
  Toggle(@level.BlockInteraction)
  Remove
  RemoveWithSupport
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

  let air = @schema.AIR_ID
  if edit is Install(_) {
    guard !door.is_upper && at(y) == Some(air) && at(y + 1) == Some(air) else {
      return false
    }
  } else {
    guard at(y) == Some(door.lower) && at(y + 1) == Some(door.upper) else {
      return false
    }
  }
  let writes : Array[BlockWrite] = []
  match edit {
    Install(actor) | Toggle(actor) => {
      guard at(y - 1) is Some(support) &&
        @block.has_full_horizontal_face(support, PosY) else {
        return false
      }
      let next = if edit is Toggle(_) { door.toggled() } else { door }
      guard actor.fits(next.lower, x, y, z) && actor.fits(next.upper, x, y + 1, z) else {
        return false
      }
      writes.push({ x, y, z, id: next.lower })
      writes.push({ x, y: y + 1, z, id: next.upper })
    }
    Remove | RemoveWithSupport => {
      if edit is RemoveWithSupport {
        writes.push({ x, y: y - 1, z, id: air })
      }
      writes.push({ x, y, z, id: air })
      writes.push({ x, y: y + 1, z, id: air })
    }
  }
  self.commit_block_writes(writes, None) is Ok(_)
}
