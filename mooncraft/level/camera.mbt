///|
/// Unlike block selection, tangency is clear and a sweep starting inside
/// stops at the origin, not at the exit face.
fn clip_travel(
  origin : FixedArray[Double],
  offset : FixedArray[Double],
  padding : Double,
  cell : FixedArray[Int32],
  box : @shape.Box,
  limit : Double,
) -> Double {
  for axis = 0, near = 0.0, far = limit; axis < 3; {
    let lo = cell[axis].to_double() + box.min[axis].to_double() - padding
    let hi = cell[axis].to_double() + box.max[axis].to_double() + padding
    let start = origin[axis]
    let delta = offset[axis]
    guard delta != 0.0 else {
      guard start > lo && start < hi else { return limit }
      continue axis + 1, near, far
    }
    let a = (lo - start) / delta
    let b = (hi - start) / delta
    let entry = near.max(a.min(b))
    let exit = far.min(a.max(b))
    guard entry < exit else { return limit }
    continue axis + 1, entry, exit
  } nobreak {
    near
  }
}

///|
priv enum TerrainProbe {
  Camera
  Projectile(World)
}

///|
pub enum TerrainTravel {
  Free
  Collision(Double)
  Unloaded(Double)
}

///|
pub fn TerrainTravel::fraction(self : TerrainTravel) -> Double {
  match self {
    Free => 1.0
    Collision(t) | Unloaded(t) => t
  }
}

///|
let unloaded_cell : @shape.Box = {
  min: [0.0F, 0.0F, 0.0F],
  max: [1.0F, 1.0F, 1.0F],
}

///|
fn TerrainProbe::sweep(
  self : TerrainProbe,
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  origin : FixedArray[Double],
  offset : FixedArray[Double],
  padding : Double,
) -> TerrainTravel {
  fn span(axis : Int32) -> (Int32, Int32) {
    let start = origin[axis]
    let end = start + offset[axis]
    (
      (start.min(end) - padding).floor().to_int(),
      (start.max(end) + padding).ceil().to_int(),
    )
  }
  let (x0, x1) = span(0)
  let (y0, y1) = span(1)
  let (z0, z1) = span(2)
  let mut travel : TerrainTravel = Free
  for x in x0..<x1 {
    for y in y0..<y1 {
      for z in z0..<z1 {
        guard get_block_id(chunk_map, size, x, y, z) is Some(id) else {
          guard self is Projectile(world) else { continue }
          // Sky above a resident column is empty. A missing column clips
          // the actual path, not every diagonal crossing its swept bounds.
          if y > world.max_y() &&
            chunk_map.contains(BlockAddress::new(size, x, world.min_y(), z).chunk_key()) {
            continue
          }
          let t = clip_travel(origin, offset, padding, [x, y, z], unloaded_cell, 1.0)
          if t < 1.0 && t <= travel.fraction() {
            travel = Unloaded(t)
          }
          continue
        }
        guard id != @schema.AIR_ID &&
          @block.lookup_by_internal_id(id) is Some(block) else {
          continue
        }
        let cell : FixedArray[Int32] = [x, y, z]
        for box in bounds_at(block, chunk_map, size, x, y, z).collision_boxes() {
          let limit = travel.fraction()
          let t = clip_travel(origin, offset, padding, cell, box, limit)
          if t < limit {
            travel = Collision(t)
            if t == 0.0 && self is Camera { return travel }
          }
        }
      }
    }
  }
  travel
}

///|
/// Fraction of the full eye-to-camera offset available before collision.
pub fn camera_travel(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  origin : FixedArray[Double],
  offset : FixedArray[Double],
  padding : Double,
) -> Double {
  TerrainProbe::Camera.sweep(chunk_map, size, origin, offset, padding).fraction()
}

///|
pub fn World::projectile_travel(
  self : World,
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  origin : FixedArray[Double],
  offset : FixedArray[Double],
  radius : Double,
) -> TerrainTravel {
  TerrainProbe::Projectile(self).sweep(chunk_map, size, origin, offset, radius)
}
