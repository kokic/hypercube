///|
/// Sweep the camera centre against an expanded box. Unlike block selection,
/// tangency is clear and starting inside stops travel at the eye, not the exit.
fn clip_camera_travel(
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
/// Fraction of the full eye-to-camera offset available before collision.
/// The short camera boom only needs cells covered by its swept bounds.
pub fn camera_travel(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  origin : FixedArray[Double],
  offset : FixedArray[Double],
  padding : Double,
) -> Double {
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
  let mut travel = 1.0
  for x in x0..<x1 {
    for y in y0..<y1 {
      for z in z0..<z1 {
        guard get_block_id(chunk_map, size, x, y, z) is Some(id) &&
          id != @schema.AIR_ID &&
          @block.lookup_by_internal_id(id) is Some(block) else {
          continue
        }
        let cell : FixedArray[Int32] = [x, y, z]
        for box in bounds_at(block, chunk_map, size, x, y, z).collision_boxes() {
          travel = clip_camera_travel(origin, offset, padding, cell, box, travel)
          if travel == 0.0 {
            return 0.0
          }
        }
      }
    }
  }
  travel
}
