///|
priv struct BlockPlacement {
  index : Int32
  id : UInt32
}

///|
/// Terrain and cacti are filled before trees. Test the destination when
/// writing, since a deferred placement can precede its terrain generation.
fn BlockPlacement::apply(self : BlockPlacement, chunk : Chunk) -> Unit {
  if chunk.tile_map[self.index] == @schema.AIR_ID {
    chunk.tile_map[self.index] = self.id
  }
}

///|
pub struct ChunkRegion {
  world : World
  chunk : Chunk
}

///|
pub fn ChunkRegion::new(world : World, chunk : Chunk) -> ChunkRegion {
  ChunkRegion::{ world, chunk, }
}

///|
pub fn ChunkRegion::set_block(
  self : ChunkRegion,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  id : UInt32,
) -> Unit {
  guard wy >= self.world.min_y() && wy <= self.world.max_y() else { return }
  let address = BlockAddress::new(CHUNK_X_SIZE, wx, wy, wz)
  let placement = BlockPlacement::{ index: address.index(CHUNK_X_SIZE), id, }
  if address.cx == self.chunk.x &&
    address.cy == self.chunk.y &&
    address.cz == self.chunk.z {
    placement.apply(self.chunk)
  } else {
    self.world.pending_tree_blocks
    .get_or_init(address.chunk_key(), () => [])
    .push(placement)
  }
}

///|
pub fn World::apply_pending_to_chunk(self : World, chunk : Chunk) -> Unit {
  let key = chunk.chunk_key()
  guard self.pending_tree_blocks.get(key) is Some(placements) else { return }
  for placement in placements {
    placement.apply(chunk)
  }
  self.pending_tree_blocks.remove(key)
}
