///|
const MELEE_REACH : Double = 3.0

///|
let rockshell_body : WildlifeBody = { half_width: 0.4, height: 0.7, }

///|
pub struct MeleeTarget {
  priv id : String
  priv position : @entity.EntityPosition
  distance : Double
}

///|
fn rockshell_contact(
  eye : @camera.Camera,
  pos : @entity.EntityPosition,
) -> Double? {
  // Clip the forward ray to the body, not the centre of its floor cell.
  // An eye already inside the body has immediate contact.
  for axis = 0, near = 0.0, far = MELEE_REACH; axis < 3; {
    let center = match axis {
      0 => pos.x
      1 => pos.y + rockshell_body.height / 2.0
      _ => pos.z
    }
    let radius = if axis == 1 {
      rockshell_body.height / 2.0
    } else {
      rockshell_body.half_width
    }
    let offset = center - eye.position[axis]
    let direction = eye.direction[axis]
    guard direction != 0.0 else {
      guard offset.abs() <= radius else { return None }
      continue axis + 1, near, far
    }
    let a = (offset - radius) / direction
    let b = (offset + radius) / direction
    let entry = near.max(a.min(b))
    let exit = far.min(a.max(b))
    guard entry <= exit && exit > 0.0 else { return None }
    continue axis + 1, entry, exit
  } nobreak {
    Some(near)
  }
}

///|
pub fn MobRuntime::melee_target(
  self : MobRuntime,
  eye : @camera.Camera,
  block : @level.RaycastResult?,
) -> MeleeTarget? {
  let mut closest : MeleeTarget? = None
  for id in self.rockshells.residents.keys() {
    guard self.entity_runtime.position(id) is Some(pos) &&
      rockshell_contact(eye, pos) is Some(distance) &&
      block.map_or(true, hit => distance < hit.distance) &&
      closest.map_or(true, hit => distance < hit.distance) else {
      continue
    }
    closest = Some({ id, position: pos, distance, })
  }
  closest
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
