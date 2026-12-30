///|
const CHEESE_CAVE_FREQ : Double = 0.028

///|
const CAVE_REGION_FREQ : Double = 0.009

///|
/// Protective layers are physical blocks, like tunnel radii, not field units.
const SUBMERGED_ROCK_COVER : Int32 = 8

///|
const CHAMBER_HEADROOM : Int32 = 11

///|
fn density_between_knots(lower : Double, upper : Double, t : Double) -> Double {
  lower + (upper - lower) * t
}

///|
fn terrain_shape_density(
  world : World,
  column : TerrainColumn,
  wy : Int32,
  shape : TerrainShape,
) -> Double {
  let x = world.terrain_field_x(column.wx)
  let y = world.terrain_field_y(wy)
  let z = world.terrain_field_z(column.wz)
  let river = river_channel_weight(column.sample)
  let base_3d = world.terrain_noise.terrain.sample(x, y, z) *
    (1.0 - river * 0.92)
  let depth = (128.0 - y) / 128.0 + shape.offset
  let slope = depth * shape.factor
  let density = (if slope < 0.0 { slope } else { slope * 4.0 }) + base_3d
  // Fade to air below the world ceiling, including the optional shorter worlds.
  let top_slide = smoothstep(
    world.max_y().to_double() - 24.0,
    world.max_y().to_double() - 4.0,
    wy.to_double(),
  )
  density * (1.0 - top_slide) - top_slide
}

///|
/// Decide before carving: a dry hill can have a cave mouth, but a natural
/// water bed must retain its cap even when noise lowers it below the spline.
fn highest_chamber_y(
  world : World,
  column : TerrainColumn,
  rock_top : Int32,
) -> Int32 {
  if rock_top < world.sea_level() {
    rock_top - SUBMERGED_ROCK_COVER - 1
  } else {
    (column.surface + CHAMBER_HEADROOM).min(rock_top)
  }
}

///|
fn in_cave_region(world : World, x : Double, y : Double, z : Double) -> Bool {
  world.terrain_noise.cave_region.gen3d(
    (x + 557.0) * CAVE_REGION_FREQ,
    y * CAVE_REGION_FREQ,
    (z - 881.0) * CAVE_REGION_FREQ,
  ) > -0.18
}

///|
fn carve_chambers(
  world : World,
  column : TerrainColumn,
  rock_top : Int32,
  densities : Array[Double],
) -> Unit {
  let x = world.terrain_field_x(column.wx)
  let z = world.terrain_field_z(column.wz)
  let min_y = world.min_y()
  let ceiling = highest_chamber_y(world, column, rock_top)
  let chamber_threshold = 0.48 + column.sample.erosion * 0.05
  for wy in (min_y + 5)..=ceiling {
    guard densities[wy - min_y] > 0.0 else { continue }
    let y = world.terrain_field_y(wy)
    guard in_cave_region(world, x, y, z) else { continue }
    let cheese = world.terrain_noise.cave_cheese.gen3d(
      x * CHEESE_CAVE_FREQ,
      y * CHEESE_CAVE_FREQ * 0.72,
      z * CHEESE_CAVE_FREQ,
    )
    if cheese > chamber_threshold {
      densities[wy - min_y] = -1.0
    }
  }
}
