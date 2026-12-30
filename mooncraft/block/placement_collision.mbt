///|
/// Check placement against an entity body using the block's collision boxes.
/// An empty position means that placement has no entity collision constraint.
pub fn Bounds::fits(
  self : Bounds,
  player_pos : Array[Double],
  entity_height : Double,
  entity_radius : Double,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Bool {
  guard player_pos.length() >= 3 else { true }
  fn overlaps(box : @shape.Box, axis : Int32, cell : Int32) -> Bool {
    let origin = player_pos[axis]
    let lo = cell.to_double() + box.min[axis].to_double()
    let hi = cell.to_double() + box.max[axis].to_double()
    let (below, above) = if axis == 1 {
      (0.0, entity_height)
    } else {
      (entity_radius, entity_radius)
    }
    // Either calculation can round a touching face into the other body
    // (e.g. 2.3 - 0.3 < 2). Require penetration in both coordinate frames.
    origin + above > lo && origin > lo - above &&
    origin - below < hi && origin < hi + below
  }
  for box in self.collision_boxes() {
    if overlaps(box, 0, wx) && overlaps(box, 1, wy) && overlaps(box, 2, wz) {
      return false
    }
  }
  true
}
