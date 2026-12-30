///|
fn tunnel_roof_at(world : World, column : TerrainColumn) -> Int32 {
  let cover = if is_wet_surface_biome(column.surface_biome) { 8 } else { 4 }
  let limit = highest_cave_y(column)
  let base = world.min_y()
  let step = DENSITY_SAMPLE_STEP
  let start = base + @util.floor_div(limit + cover - base, step) * step
  let shape = TerrainShape::at_column(world, column)
  // Only consecutive positive knots prove solid cover under the fill pass's
  // linear interpolation. Skip farther through air, never across that cover.
  for wy = start, top = start, stride = step {
    guard wy > base else { break base }
    if terrain_shape_density(world, column, wy, shape) > 0.0 {
      if top - wy >= cover {
        break top - cover
      }
      continue wy - step, top, step
    }
    let next = wy - stride
    let next_stride = if wy > column.surface { step } else { stride * 2 }
    continue next, next, next_stride
  }
}
