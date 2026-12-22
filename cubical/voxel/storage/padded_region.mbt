///|
/// Sample a cubic region plus one voxel of padding on all sides, in YZX order.
/// `origin` is the world position of the region's first unpadded voxel.
/// Chunk size and region size must be positive, and resident chunk arrays must
/// contain chunk_size^3 cells in YZX order. Missing chunks use `empty`.
/// Each touched chunk is resolved at most once, including missing chunks.
pub fn[T] build_padded_region(
  chunk_size : Int32,
  region_size : Int32,
  origin : (Int32, Int32, Int32),
  empty : T,
  chunk_at : (Int32, Int32, Int32) -> Array[T]?,
) -> Array[T] {
  let stride = region_size + 2
  let out = Array::make(stride * stride * stride, empty)
  let cache : Map[(Int32, Int32, Int32), Array[T]?] = Map([])
  let (ox, oy, oz) = origin
  for y in 0..<stride {
    for z in 0..<stride {
      for x in 0..<stride {
        let address = @geometry.BlockAddress::new(
          chunk_size,
          ox + x - 1,
          oy + y - 1,
          oz + z - 1,
        )
        let key = (address.cx, address.cy, address.cz)
        let data = cache
          .get(key)
          .unwrap_or_else(() => {
            let data = chunk_at(address.cx, address.cy, address.cz)
            cache[key] = data
            data
          })
        if data is Some(cells) {
          out[(y * stride + z) * stride + x] = cells[address.index(chunk_size)]
        }
      }
    }
  }
  out
}
