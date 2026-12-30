///|
#derive(Eq)
priv struct WeatherSurface {
  y : Double
  water : Bool
  sway : Double
}

///|
fn weather_surface(
  chunks : @chunk.ChunkRuntime,
  x : Double,
  z : Double,
) -> WeatherSurface? {
  let size = chunks.chunk_size
  let (wx, wz) = (x.floor().to_int(), z.floor().to_int())
  let cell = @level.BlockAddress::new(size, wx, 0, wz)
  let (u, v) = (x - wx.to_double(), z - wz.to_double())
  // Keep the whole drift path within the same vertical opening. Even a box
  // missed by the center ray can bound that opening (e.g. a vertical slab).
  let margin = u.min(1.0 - u).min(v).min(1.0 - v)
  for cy = chunks.chunk_max_y, sway = margin; cy >= chunks.chunk_min_y; {
    let key = @level.chunk_key_by_chunk_xyz(cell.cx, cy, cell.cz)
    guard chunks.chunk_map.get(key) is Some(data) else { return None }
    let remaining = for row = size - 1, radius = sway; row >= 0; {
      let id = data[@level.get_linear_block_index(cell.x, row, cell.z)]
      guard id != @schema.AIR_ID &&
        @block.lookup_by_internal_id(id) is Some(block) else {
        continue row - 1, radius
      }
      let (top, bound) = @level.bounds_at(block, chunks.chunk_map, size, wx, cy * size + row, wz)
        .raycast_boxes(true)
        .fold(init=(None, radius), (acc, box) => {
          let (top, bound) = acc
          let (x0, x1) = (box.min[0].to_double(), box.max[0].to_double())
          let (z0, z1) = (box.min[2].to_double(), box.max[2].to_double())
          let limit = bound
            .min((u - x0).abs())
            .min((u - x1).abs())
            .min((v - z0).abs())
            .min((v - z1).abs())
          guard u >= x0 && u <= x1 && v >= z0 && v <= z1 else { (top, limit) }
          let y = box.max[1].to_double()
          (Some(y.max(top.unwrap_or(y))), limit)
        })
      if top is Some(height) {
        return Some({
          y: (cy * size + row).to_double() + height,
          water: block.is_water(),
          sway: bound,
        })
      }
      continue row - 1, bound
    } nobreak {
      radius
    }
    continue cy - 1, remaining
  } nobreak {
    None
  }
}
