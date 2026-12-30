///|
pub enum DoorEditError {
  Occupied
  Incomplete
  Protected
}

///|
pub fn DoorEditError::to_string(self : DoorEditError) -> String {
  match self {
    Occupied => "A door needs two empty spaces"
    Incomplete => "Place both matching halves of a door together"
    Protected => "Remove the door first"
  }
}

///|
pub fn support_hint(fixture : @block.Attachment) -> String {
  match fixture {
    Wheat => "Wheat needs farmland underneath"
    Door => "A door needs solid support underneath"
    StandingWaymark => "A waymark needs a full supporting face underneath"
    StandingLantern | HangingLantern =>
      "A lantern needs a full supporting face on the floor or ceiling"
    MountedTorch(_) => "A torch needs support underneath or on the wall behind it"
    WallMount(_) => "Attach ladders and trapdoors to a full wall face"
  }
}

///|
/// All fixtures are player edits. Reading their overrides also covers a
/// wall mount across a chunk boundary when its column has been evicted.
fn ChunkRuntime::each_attachment(
  self : ChunkRuntime,
  support : @schema.BlockPos,
  visit : (@schema.BlockPos, @block.Block, @block.Attachment) -> Unit,
) -> Unit {
  for face in @geometry.faces {
    let pos = face.name.neighbor(support)
    let { x, y, z } = pos
    // Overrides outside the playable span are retained but never materialize.
    guard self.world.can_edit_block(x, y, z) else { continue }
    let key = chunk_key_by_world(self.chunk_size, x, y, z)
    guard self.edits.chunks.get(key) is Some(changes) &&
      changes.get(block_edit_key(x, y, z)) is Some(delta) &&
      @block.lookup_by_name(delta.id) is Some(block) &&
      block.attachment() is Some(fixture) && fixture.support(pos) == support else {
      continue
    }
    visit(pos, block, fixture)
  }
}

///|
/// Index only the affected structures. Several fixtures can share a support.
priv struct StructureWrites {
  halves : Map[(Int32, Int32, Int32), @block.DoorPair]
  attachments : Map[(Int32, Int32, Int32), @block.Attachment]
  supports : Map[(Int32, Int32, Int32), @schema.InternalID?]
}

///|
fn StructureWrites::track(
  self : StructureWrites,
  pos : @schema.BlockPos,
  fixture : @block.Attachment,
) -> Unit {
  self.attachments[(pos.x, pos.y, pos.z)] = fixture
  let { x, y, z } = fixture.support(pos)
  self.supports[(x, y, z)] = None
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
  let pos = @schema.BlockPos(x, y, z)
  if @block.door_pair(id) is Some(pair) {
    guard reset || current == @schema.AIR_ID else { return Err(Door(Occupied)) }
    self.halves[(x, y, z)] = pair
  }
  if @block.attachment(id) is Some(fixture) {
    self.track(pos, fixture)
  }
  guard !reset && current != id && current != @schema.AIR_ID else { return Ok(()) }
  guard @block.door_pair(current) is None else { return Err(Door(Protected)) }
  chunk.each_attachment(pos, (neighbor, _, fixture) => self.track(neighbor, fixture))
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
    // A region edit may also remove or reorient the fixture itself.
    if @block.attachment(id) is Some(fixture) {
      self.attachments[key] = fixture
    } else {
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
    let (fx, fy, fz) = key
    let { x, y, z } = fixture.support(@schema.BlockPos(fx, fy, fz))
    let support = match self.supports[(x, y, z)] {
      Some(id) => id
      None => {
        // A reset leaves only the protected grass floor and occupied
        // containers, which must be present in the incoming writes.
        guard chunk.world.contains_y(y) &&
          (!reset || y == @level.design_surface_height()) else {
          return Err(Unsupported(fixture))
        }
        guard @level.get_block_id(chunk.chunk_map, chunk.chunk_size, x, y, z)
          is Some(id) else {
          return Err(Unloaded)
        }
        id
      }
    }
    guard fixture.supported_by(support) else {
      return Err(Unsupported(fixture))
    }
  }
  Ok(())
}
