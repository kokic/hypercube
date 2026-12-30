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
priv enum Attachment {
  Door
  Lantern(@geometry.FaceName)
}

///|
fn Attachment::support_y(self : Attachment, y : Int32) -> Int32 {
  if self is Lantern(NegY) { y + 1 } else { y - 1 }
}

///|
fn Attachment::unsupported(self : Attachment) -> BlockEditError {
  match self {
    Door => Door(Unsupported)
    Lantern(_) => UnsupportedLantern
  }
}

///|
/// Only index the affected structures, not an entire terrain edit. Two
/// lanterns can share a support from opposite sides.
priv struct StructureWrites {
  halves : Map[(Int32, Int32, Int32), @block.DoorPair]
  attachments : Map[(Int32, Int32, Int32), Attachment]
  supports : Map[(Int32, Int32, Int32), @schema.InternalID?]
}

///|
fn StructureWrites::track(
  self : StructureWrites,
  x : Int32,
  y : Int32,
  z : Int32,
  fixture : Attachment,
) -> Unit {
  self.attachments[(x, y, z)] = fixture
  self.supports[(x, fixture.support_y(y), z)] = None
}

///|
fn StructureWrites::record(
  self : StructureWrites,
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
      self.track(x, y, z, Door)
    }
  } else if @block.lantern_support_face(id) is Some(face) {
    self.track(x, y, z, Lantern(face))
  }
  guard !reset && current != id && current != @schema.AIR_ID else { return Ok(()) }
  guard @block.door_pair(current) is None else { return Err(Door(Protected)) }
  for row in [y + 1, y - 1] {
    guard chunk.world.contains_y(row) else { continue }
    guard @level.get_block_id(chunk.chunk_map, chunk.chunk_size, x, row, z)
      is Some(neighbor) else { return Err(Unloaded) }
    if row > y && @block.door_pair(neighbor) is Some({ is_upper: false, .. }) {
      self.track(x, row, z, Door)
    } else if @block.lantern_support_face(neighbor) is Some(face) &&
      Attachment::Lantern(face).support_y(row) == y {
      self.track(x, row, z, Lantern(face))
    }
  }
  Ok(())
}

///|
fn StructureWrites::resolve(
  self : StructureWrites,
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
    // A region edit may also remove or reorient the lantern itself.
    if @block.lantern_support_face(id) is Some(face) {
      self.attachments[key] = Lantern(face)
    } else if self.attachments.get(key) is Some(Lantern(_)) {
      self.attachments.remove(key)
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
  for key, fixture in self.attachments {
    let (x, row, z) = key
    let y = fixture.support_y(row)
    let support = match self.supports[(x, y, z)] {
      Some(id) => id
      None => {
        // A reset leaves only the protected grass floor and occupied
        // containers, which must be present in the incoming writes.
        guard chunk.world.contains_y(y) &&
          (!reset || y == @level.design_surface_height()) else {
          return Err(fixture.unsupported())
        }
        guard @level.get_block_id(chunk.chunk_map, chunk.chunk_size, x, y, z)
          is Some(id) else {
          return Err(Unloaded)
        }
        id
      }
    }
    let face = match fixture {
      Door => @geometry.FaceName::PosY
      Lantern(face) => face
    }
    guard @block.has_full_horizontal_face(support, face) else {
      return Err(fixture.unsupported())
    }
  }
  Ok(())
}
