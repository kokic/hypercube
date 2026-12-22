///|
const CHUNK_SIZE : Int32 = 16

///|
priv struct Chunk {
  cells : Array[@util.Rgba?]
  mut count : Int32
}

///|
/// Sparse, editable voxel storage. Missing cells are air. Each world owns its
/// data and pending mesh updates; it has no game registry or browser callbacks.
pub struct World {
  priv chunks : Map[(Int32, Int32, Int32), Chunk]
  priv dirty : Map[(Int32, Int32, Int32), Bool]
}

///|
pub fn World::new() -> World {
  { chunks: {}, dirty: {}, }
}

///|
pub fn World::get_block(
  self : World,
  x : Int32,
  y : Int32,
  z : Int32,
) -> @util.Rgba? {
  let address = @geometry.BlockAddress::new(CHUNK_SIZE, x, y, z)
  self.chunks
  .get((address.cx, address.cy, address.cz))
  .bind(chunk => chunk.cells[address.index(CHUNK_SIZE)])
}

///|
/// Write a cube, allocating its chunk on demand. None removes a cube.
/// Returns whether the cell changed. Neighboring faces and corner lighting are
/// invalidated too, including across diagonal chunk boundaries.
pub fn World::set_block(
  self : World,
  x : Int32,
  y : Int32,
  z : Int32,
  color : @util.Rgba?,
) -> Bool {
  let previous = self.get_block(x, y, z)
  guard previous != color else { false }
  let address = @geometry.BlockAddress::new(CHUNK_SIZE, x, y, z)
  let key = (address.cx, address.cy, address.cz)
  let chunk = self.chunks
    .get(key)
    .unwrap_or_else(() => {
      let chunk = {
        cells: Array::make(CHUNK_SIZE * CHUNK_SIZE * CHUNK_SIZE, None),
        count: 0,
      }
      self.chunks[key] = chunk
      chunk
    })
  chunk.cells[address.index(CHUNK_SIZE)] = color
  if previous is None {
    chunk.count += 1
  }
  if color is None {
    chunk.count -= 1
  }
  if chunk.count == 0 {
    self.chunks.remove(key)
  }
  let min = @geometry.BlockAddress::new(CHUNK_SIZE, x - 1, y - 1, z - 1)
  let max = @geometry.BlockAddress::new(CHUNK_SIZE, x + 1, y + 1, z + 1)
  for cy in min.cy..<(max.cy + 1) {
    for cz in min.cz..<(max.cz + 1) {
      for cx in min.cx..<(max.cx + 1) {
        let affected = (cx, cy, cz)
        if affected == key || self.chunks.contains(affected) {
          self.dirty[affected] = true
        }
      }
    }
  }
  true
}

///|
/// Fill a half-open box [min, max). Reversed or empty bounds do no work.
pub fn World::fill(
  self : World,
  min : (Int32, Int32, Int32),
  max : (Int32, Int32, Int32),
  color : @util.Rgba?,
) -> Unit {
  let (x0, y0, z0) = min
  let (x1, y1, z1) = max
  for y in y0..<y1 {
    for z in z0..<z1 {
      for x in x0..<x1 {
        ignore(self.set_block(x, y, z, color))
      }
    }
  }
}
