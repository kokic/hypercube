///|
pub enum DoorEditError {
  Occupied
  Incomplete
  Unsupported
  Protected
}

///|
pub fn DoorEditError::to_string(self : DoorEditError) -> String {
  match self {
    Occupied => "A door needs two empty spaces"
    Incomplete => "Place both matching halves of a door together"
    Unsupported => "A door needs solid support underneath"
    Protected => "Remove the door first"
  }
}

///|
/// Only door cells and their supports need a preview of the batch. A terrain
/// edit that touches no doors never builds an index of all its writes.
priv struct DoorWrites {
  halves : Map[(Int32, Int32, Int32), @block.DoorPair]
  supports : Map[(Int32, Int32, Int32), @schema.InternalID?]
}

///|
fn DoorWrites::record(
  self : DoorWrites,
  chunk : ChunkRuntime,
  write : BlockWrite,
  current : @schema.InternalID,
  reset : Bool,
) -> Result[Unit, BlockEditError] {
  let { x, y, z, id, } = write
  if @block.door_pair(id) is Some(pair) {
    guard reset || current == @schema.AIR_ID else { return Err(Door(Occupied)) }
    self.halves[(x, y, z)] = pair
    if !pair.is_upper {
      self.supports[(x, y - 1, z)] = None
    }
  } else if !reset && current != id && current != @schema.AIR_ID {
    guard @block.door_pair(current) is None else { return Err(Door(Protected)) }
    if !@block.supports_door(id) && chunk.world.contains_y(y + 1) {
      guard @level.get_block_id(chunk.chunk_map, chunk.chunk_size, x, y + 1, z)
        is Some(above) else {
        return Err(Unloaded)
      }
      if @block.door_pair(above) is Some({ is_upper: false, .. }) {
        self.supports[(x, y, z)] = None
      }
    }
  }
  Ok(())
}

///|
fn DoorWrites::resolve(
  self : DoorWrites,
  chunk : ChunkRuntime,
  writes : Array[BlockWrite],
  reset : Bool,
) -> Result[Unit, BlockEditError] {
  guard !self.halves.is_empty() || !self.supports.is_empty() else {
    return Ok(())
  }
  for write in writes {
    let { x, y, z, id, } = write
    let key = (x, y, z)
    if self.supports.contains(key) {
      self.supports[key] = Some(id)
    }
    if self.halves.get(key) is Some(pair) {
      let expected = if pair.is_upper { pair.upper } else { pair.lower }
      guard id == expected else { return Err(Door(Incomplete)) }
    }
  }
  // Neither half can be borrowed from an old door in the destination.
  for key, pair in self.halves {
    let (x, y, z) = key
    guard self.halves.get((x, pair.other_y(y), z)) is Some(other) &&
      pair.matches(other) else {
      return Err(Door(Incomplete))
    }
  }
  for key, written in self.supports {
    let (x, y, z) = key
    let support = match written {
      Some(id) => id
      None => {
        // A reset leaves only the protected grass floor and occupied
        // containers, which must be present in the incoming writes.
        guard chunk.world.contains_y(y) &&
          (!reset || y == @level.design_surface_height()) else {
          return Err(Door(Unsupported))
        }
        guard @level.get_block_id(chunk.chunk_map, chunk.chunk_size, x, y, z)
          is Some(id) else {
          return Err(Unloaded)
        }
        id
      }
    }
    guard @block.supports_door(support) else { return Err(Door(Unsupported)) }
  }
  Ok(())
}
