///|
pub(all) enum GroundDustKind {
  Stride(Double, Double)
  Impact(Double)
}

///|
pub struct GroundDust {
  kind : GroundDustKind
  contact : GroundContact
}

///|
pub struct GroundContact {
  block_id : @schema.InternalID
  x : Double
  y : Double
  z : Double
}

///|
const DUST_STRIDE : Double = 0.85

///|
struct GroundTrail {
  mut last_position : Array[Double]?
  mut dust_distance : Double
  mut step_phase : Double
}

///|
pub fn GroundTrail::new() -> GroundTrail {
  { last_position: None, dust_distance: 0.0, step_phase: 0.0, }
}

///|
pub fn gait_cycle_length(speed : Double) -> Double {
  1.45 + 0.30 * speed
}

///|
// The player's centre can be over air. Select the largest contact patch on
// the face reached by the ground sweep, and emit from inside that patch.
fn PlayerCollider::contact_patch(
  self : PlayerCollider,
  pos : Array[Double],
) -> GroundContact? {
  guard self.ground_contact(pos) is Some(hit) else { return None }
  let y = hit.face.ceil().to_int() - 1
  let (x0, x1) = self.span(pos, 0)
  let (z0, z1) = self.span(pos, 2)
  let mut best : GroundContact? = None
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
      let bounds = @level.bounds_at(block, self.chunk_map, self.size, x, y, z)
      for box in bounds.collision_boxes() {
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
fn PlayerCollider::in_lava(self : PlayerCollider, pos : Array[Double]) -> Bool {
  is_player_in_lava(
    self.chunk_map, self.size, pos[0], pos[1], pos[2], self.entity_height,
    self.entity_radius,
  )
}

///|
pub fn GroundTrail::observe(
  self : GroundTrail,
  player : PlayerRuntime,
  start : Array[Double],
  fall_speed : Double,
  emit : (GroundDust) -> Unit,
  step : (@schema.InternalID) -> Unit,
  delta~ : Double,
) -> Unit {
  // Teleport may retain velocity from the previous fall. Only count a
  // contact if this movement began where the preceding tick ended.
  let end = player.position
  let continuous = self.last_position == Some(start)
  self.last_position = Some(end)
  let previous = self.dust_distance
  let phase = self.step_phase
  self.dust_distance = 0.0
  self.step_phase = 0.0
  guard continuous && player.on_ground && !player.vitals.dead else { return }
  let collider = player.collider()
  let descending = start[1] > end[1]
  // Walking down a half-step lowers the feet without a falling velocity.
  if descending && fall_speed > 0.0 {
    if fall_speed >= 3.0 && !collider.in_water(start) &&
      !collider.in_water(end) && collider.contact_patch(end) is Some(contact) {
      emit({ kind: Impact(fall_speed), contact, })
    }
    return
  }
  guard !(player.pace is Idle) && delta > 0.0 else { return }
  let dx = end[0] - start[0]
  let dz = end[2] - start[2]
  let length = (dx * dx + dz * dz).sqrt()
  guard length > 0.0 && !collider.in_water(start) && !collider.in_water(end) else {
    return
  }
  if !collider.in_lava(start) && !collider.in_lava(end) {
    let next = phase + length / gait_cycle_length(length / delta)
    self.step_phase = next % 1.0
    if next >= 1.0 && collider.contact_patch(end) is Some(contact) {
      step(contact.block_id)
    }
  }
  guard player.pace is Sprint && !descending else { return }
  let count = ((previous + length) / DUST_STRIDE).floor().to_int()
  self.dust_distance = previous + length - count.to_double() * DUST_STRIDE
  for i in 0..<count {
    let t = ((i + 1).to_double() * DUST_STRIDE - previous) / length
    let pos = [start[0] + dx * t, end[1], start[2] + dz * t]
    if !collider.in_water(pos) && collider.contact_patch(pos) is Some(contact) {
      emit({ kind: Stride(dx / length, dz / length), contact, })
    }
  }
}
