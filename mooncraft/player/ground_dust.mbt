///|
pub(all) enum GroundDustKind {
  Stride(Double, Double)
  Impact(Double)
}

///|
pub struct GroundDust {
  kind : GroundDustKind
  block_id : @schema.InternalID
  x : Double
  y : Double
  z : Double
}

///|
const DUST_STRIDE : Double = 0.85

///|
struct GroundDustTrail {
  mut last_position : Array[Double]
  mut distance : Double
}

///|
pub fn GroundDustTrail::new() -> GroundDustTrail {
  { last_position: [], distance: 0.0, }
}

///|
// The player's centre can be over air. Select the largest contact patch on
// the face reached by the ground sweep, and emit from inside that patch.
fn PlayerCollider::dust_at(
  self : PlayerCollider,
  pos : Array[Double],
  kind : GroundDustKind,
) -> GroundDust? {
  guard !self.in_water(pos) else { return None }
  guard self.first_face(
      pos,
      1,
      pos[1] + GROUND_PROBE_TOLERANCE,
      -2.0 * GROUND_PROBE_TOLERANCE,
      0.0,
    )
    is Some(hit) else {
    return None
  }
  let y = hit.face.ceil().to_int() - 1
  let (x0, x1) = self.span(pos, 0)
  let (z0, z1) = self.span(pos, 2)
  let mut best : GroundDust? = None
  let mut area = 0.0
  for x in x0.floor().to_int()..<x1.ceil().to_int() {
    for z in z0.floor().to_int()..<z1.ceil().to_int() {
      guard @level.get_block_id(self.chunk_map, self.size, x, y, z)
        is Some(block_id) else {
        continue
      }
      guard @block.lookup_by_internal_id(block_id) is Some(block) else {
        continue
      }
      for box in block.collision_boxes() {
        guard y.to_double() + box.max[1].to_double() == hit.face else {
          continue
        }
        let left = x0.max(x.to_double() + box.min[0].to_double())
        let right = x1.min(x.to_double() + box.max[0].to_double())
        let near = z0.max(z.to_double() + box.min[2].to_double())
        let far = z1.min(z.to_double() + box.max[2].to_double())
        guard right > left && far > near else { continue }
        let overlap = (right - left) * (far - near)
        guard overlap > area else { continue }
        area = overlap
        best = Some({
          kind,
          block_id,
          x: (left + right) * 0.5,
          y: hit.face,
          z: (near + far) * 0.5,
        })
      }
    }
  }
  best
}

///|
pub fn GroundDustTrail::observe(
  self : GroundDustTrail,
  player : PlayerRuntime,
  start : Array[Double],
  fall_speed : Double,
  emit : (GroundDust) -> Unit,
) -> Unit {
  // Teleport may retain velocity from the previous fall. Only count a
  // contact if this movement began where the preceding tick ended.
  let continuous = self.last_position == start
  self.last_position = player.position
  let previous = self.distance
  self.distance = 0.0
  guard continuous && player.on_ground && !player.vitals.dead else { return }
  let collider = PlayerCollider::{
    chunk_map: player.chunk_map,
    size: player.chunk_size,
    entity_height: player.entity_height,
    entity_radius: player.entity_radius,
  }
  let end = player.position
  if start[1] > end[1] {
    if fall_speed >= 3.0 &&
      !collider.in_water(start) &&
      collider.dust_at(end, Impact(fall_speed)) is Some(dust) {
      emit(dust)
    }
    return
  }
  guard player.move_intent.sprinting() else { return }
  let dx = end[0] - start[0]
  let dz = end[2] - start[2]
  let length = (dx * dx + dz * dz).sqrt()
  guard length > 0.0 && !collider.in_water(start) && !collider.in_water(end) else {
    return
  }
  let count = ((previous + length) / DUST_STRIDE).floor().to_int()
  self.distance = previous + length - count.to_double() * DUST_STRIDE
  for i in 0..<count {
    let t = ((i + 1).to_double() * DUST_STRIDE - previous) / length
    let pos = [start[0] + dx * t, end[1], start[2] + dz * t]
    if collider.dust_at(pos, Stride(dx / length, dz / length)) is Some(dust) {
      emit(dust)
    }
  }
}
