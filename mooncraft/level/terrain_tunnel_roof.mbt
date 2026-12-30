///|
fn tunnel_roof_at(world : World, column : TerrainColumn) -> Int32 {
  let dry_cover = 4
  let search_top = column.surface + CHAMBER_HEADROOM + dry_cover
  let base = world.min_y()
  let step = DENSITY_SAMPLE_STEP
  let start = base + @util.floor_div(search_top - base, step) * step
  let shape = TerrainShape::at_column(world, column)
  // Only consecutive positive knots prove solid cover under the fill pass's
  // linear interpolation. Skip farther through air, never across that cover.
  for wy = start, roof = None, stride = step {
    guard wy > base else { break base }
    let density = terrain_shape_density(world, column, wy, shape)
    if density > 0.0 {
      let limit = match roof {
        Some(limit) => limit
        None => {
          // A run reaching sea level proves dry ground. Infinite's waterline
          // lies between knots; use the same interpolation as terrain fill.
          let rise = world.sea_level() - wy
          let dry = if rise <= 0 {
            true
          } else if rise >= step {
            false
          } else {
            let upper = terrain_shape_density(world, column, wy + step, shape)
            let t = rise.to_double() / step.to_double()
            density_between_knots(density, upper, t) > 0.0
          }
          wy - (if dry { dry_cover } else { SUBMERGED_ROCK_COVER })
        }
      }
      if wy <= limit {
        break limit
      }
      continue wy - step, Some(limit), step
    }
    let next_stride = if wy > column.surface { step } else { stride * 2 }
    continue wy - stride, None, next_stride
  }
}
