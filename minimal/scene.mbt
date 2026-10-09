///|
pub struct Scene {
  world : @voxel.World
  background : @util.Rgba
}

///|
pub fn Scene::new(background? : String = "#000000") -> Scene {
  { world: @voxel.World::new(), background: @util.rgba(background), }
}

///|
/// Fill voxels whose centers lie within radius of a nonzero line segment.
/// Sweeping these round-ended segments produces tubes with round cross-sections.
fn fill_capsule(
  world : @voxel.World,
  start : (Double, Double, Double),
  end : (Double, Double, Double),
  radius : Double,
  color : @util.Rgba,
) -> Unit {
  let (ax, ay, az) = start
  let (bx, by, bz) = end
  let dx = bx - ax
  let dy = by - ay
  let dz = bz - az
  let length_squared = dx * dx + dy * dy + dz * dz
  let radius_squared = radius * radius
  let min_x = @math.floor(ax.min(bx) - radius).to_int()
  let min_y = @math.floor(ay.min(by) - radius).to_int()
  let min_z = @math.floor(az.min(bz) - radius).to_int()
  let max_x = @math.ceil(ax.max(bx) + radius).to_int()
  let max_y = @math.ceil(ay.max(by) + radius).to_int()
  let max_z = @math.ceil(az.max(bz) + radius).to_int()
  for y in min_y..<max_y {
    for z in min_z..<max_z {
      for x in min_x..<max_x {
        let px = x.to_double() + 0.5 - ax
        let py = y.to_double() + 0.5 - ay
        let pz = z.to_double() + 0.5 - az
        let t = ((px * dx + py * dy + pz * dz) / length_squared)
          .max(0.0)
          .min(1.0)
        let ex = px - t * dx
        let ey = py - t * dy
        let ez = pz - t * dz
        if ex * ex + ey * ey + ez * ez <= radius_squared {
          ignore(world.set_block(x, y, z, Some(color)))
        }
      }
    }
  }
}

///|
/// Edit this function to build the scene. No inventory or item registry is used.
fn create_scene() -> Scene {
  let scene = Scene::new()
  let world = scene.world
  let silver = @util.rgba("#ffffff")
  // Dimensions are in voxels, chosen for shape detail independently of the view.
  let radius = 24.0
  let pitch = 64.0
  let turns = 3
  let strand_radius = 3.0
  let rung_radius = 1.5
  let rungs_per_turn = 12
  let sample_spacing = 0.5
  let height = pitch * turns.to_double()
  let circumference = 2.0 * @math.PI * radius
  let curve_length = (circumference * circumference + pitch * pitch).sqrt() *
    turns.to_double()
  let steps = @math.ceil(curve_length / sample_spacing).to_int()
  let point = (rise : Double, side : Double) => {
    let angle = 2.0 * @math.PI * rise / pitch
    (
      side * radius * @math.cos(angle),
      1.0 - height * 0.5 + rise,
      side * radius * @math.sin(angle),
    )
  }
  // Sub-voxel segments approximate the smooth helix before voxelizing its tube.
  for step in 0..<steps {
    let rise = height * step.to_double() / steps.to_double()
    let next_rise = height * (step + 1).to_double() / steps.to_double()
    for side in [-1.0, 1.0] {
      fill_capsule(
        world,
        point(rise, side),
        point(next_rise, side),
        strand_radius,
        silver,
      )
    }
  }
  let rung_count = turns * rungs_per_turn
  for rung in 0..<(rung_count + 1) {
    let rise = height * rung.to_double() / rung_count.to_double()
    fill_capsule(
      world,
      point(rise, -1.0),
      point(rise, 1.0),
      rung_radius,
      silver,
    )
  }
  scene
}
