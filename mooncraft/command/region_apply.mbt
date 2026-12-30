///|
fn RegionEdit::apply(
  self : RegionEdit,
  player : @player.PlayerRuntime,
  chunk : @chunk.ChunkRuntime,
) -> Int32 raise CommandError {
  let size = chunk.chunk_size
  let chunks = chunk.chunk_map()
  let first = @level.BlockAddress::new(size, self.min_x, self.min_y, self.min_z)
  let last = @level.BlockAddress::new(size, self.max_x, self.max_y, self.max_z)
  // Chunk residency cannot change during this synchronous edit.
  for cy in first.cy..<=last.cy {
    for cz in first.cz..<=last.cz {
      for cx in first.cx..<=last.cx {
        guard chunks.contains(@level.chunk_key_by_chunk_xyz(cx, cy, cz)) else {
          raise CommandError::UnloadedRegion
        }
      }
    }
  }
  let writes : Array[@chunk.BlockWrite] = []
  for y in self.min_y..<=self.max_y {
    for z in self.min_z..<=self.max_z {
      for x in self.min_x..<=self.max_x {
        if self.mode is Outline &&
          x != self.min_x &&
          x != self.max_x &&
          y != self.min_y &&
          y != self.max_y &&
          z != self.min_z &&
          z != self.max_z {
          continue
        }
        let current = @level.get_block_id(chunks, size, x, y, z).unwrap()
        guard current != self.target else { continue }
        if self.mode is Replace(source) && current != source {
          continue
        }
        writes.push({ x, y, z, id: self.target, })
      }
    }
  }
  apply_writes(player, chunk, writes, CommandError::UnloadedRegion)
  writes.length()
}
