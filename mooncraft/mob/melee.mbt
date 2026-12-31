///|
const MELEE_REACH : Double = 3.0

///|
let rockshell_body : WildlifeBody = { half_width: 0.4, height: 0.7, }

///|
pub struct CombatTarget {
  priv id : String
  priv position : @entity.EntityPosition
  distance : Double
}

///|
fn rockshell_contact(
  origin : FixedArray[Double],
  direction : FixedArray[Double],
  reach : Double,
  padding : Double,
  pos : @entity.EntityPosition,
) -> Double? {
  // Clip the forward ray to the body, not the centre of its floor cell.
  // A strike starting inside the body has immediate contact.
  for axis = 0, near = 0.0, far = reach; axis < 3; {
    let center = match axis {
      0 => pos.x
      1 => pos.y + rockshell_body.height / 2.0
      _ => pos.z
    }
    let radius = if axis == 1 {
      rockshell_body.height / 2.0 + padding
    } else {
      rockshell_body.half_width + padding
    }
    let offset = center - origin[axis]
    let component = direction[axis]
    guard component != 0.0 else {
      guard offset.abs() <= radius else { return None }
      continue axis + 1, near, far
    }
    let a = (offset - radius) / component
    let b = (offset + radius) / component
    let entry = near.max(a.min(b))
    let exit = far.min(a.max(b))
    guard entry <= exit && exit > 0.0 else { return None }
    continue axis + 1, entry, exit
  } nobreak {
    Some(near)
  }
}

///|
fn MobRuntime::combat_target(
  self : MobRuntime,
  origin : FixedArray[Double],
  direction : FixedArray[Double],
  reach : Double,
  padding : Double,
  obstruction : Double?,
) -> CombatTarget? {
  let mut closest : CombatTarget? = None
  for id in self.rockshells.residents.keys() {
    guard self.entity_runtime.position(id) is Some(pos) &&
      rockshell_contact(origin, direction, reach, padding, pos) is Some(distance) &&
      obstruction.map_or(true, limit => distance < limit) &&
      closest.map_or(true, hit => distance < hit.distance) else {
      continue
    }
    closest = Some({ id, position: pos, distance, })
  }
  closest
}

///|
pub fn MobRuntime::melee_target(
  self : MobRuntime,
  eye : @camera.Camera,
  block : @level.RaycastResult?,
) -> CombatTarget? {
  self.combat_target(
    eye.position, eye.direction, MELEE_REACH, 0.0, block.map(hit => hit.distance),
  )
}

///|
pub fn MobRuntime::projectile_target(
  self : MobRuntime,
  origin : FixedArray[Double],
  offset : FixedArray[Double],
  radius : Double,
  terrain : @level.TerrainTravel,
) -> CombatTarget? {
  guard !self.rockshells.residents.is_empty() else { return None }
  let dx = offset[0]
  let dy = offset[1]
  let dz = offset[2]
  let length = (dx * dx + dy * dy + dz * dz).sqrt()
  guard length > 0.0 else { return None }
  // Leave the far endpoint to the next sweep, like terrain clipping. A body
  // never wins a tie with cover or with the edge of loaded terrain.
  self.combat_target(
    origin,
    [dx / length, dy / length, dz / length],
    length,
    radius,
    Some(length * terrain.fraction()),
  )
}

///|
fn WildlifeView::rockshell_line_clear(
  self : WildlifeView,
  pos : @entity.EntityPosition,
  target_height~ : Double,
) -> Bool {
  let y = pos.y + rockshell_body.height / 2.0
  @level.camera_travel(
    self.terrain.chunk_map,
    self.terrain.chunk_size,
    [pos.x, y, pos.z],
    [self.player.x - pos.x, self.player.y + target_height - y, self.player.z - pos.z],
    0.01,
  ) == 1.0
}
