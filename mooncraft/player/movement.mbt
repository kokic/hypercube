///|
/// Downward acceleration in blocks per second squared.
const GRAVITY : Double = 32.0

///|
/// Maximum falling speed in blocks per second.
const TERMINAL_VELOCITY : Double = 78.4

///|
/// Upward speed applied when a grounded player jumps.
const JUMP_SPEED : Double = 9.0

///|
/// Reduced gravity while submerged.
const WATER_GRAVITY : Double = 4.0

///|
/// Maximum sinking speed while submerged.
const WATER_TERMINAL_VELOCITY : Double = 4.0

///|
/// Upward swim speed while submerged and pressing up.
const WATER_JUMP_SPEED : Double = 4.0

///|
/// Result of one movement step, including the vertical state needed for
/// gravity, grounding, and fall damage.
#derive(Debug)
pub struct PlayerMotion {
  position : Array[Double]
  velocity_y : Double
  on_ground : Bool
  fall_start_y : Double?
  jumped : Bool
  priv pace : MovementPace
}

///|
pub extend PlayerMotion with Debug::{to_repr}

///|
fn resting_motion(position : Array[Double]) -> PlayerMotion {
  {
    position,
    velocity_y: 0.0,
    on_ground: false,
    fall_start_y: None,
    jumped: false,
    pace: Idle,
  }
}

///|
fn MoveInput::stride(self : MoveInput, speed : Double, delta : Double) -> Double {
  let stride = speed * delta
  let fast = if self.fast { stride * 2.0 } else { stride }
  if self.sprinting() { fast * 2.0 } else { fast }
}

///|
/// Bound the swept body before water and collision probes. Turning can rotate
/// the step, and simultaneous forward and lateral input is not normalized.
pub fn PlayerRuntime::collision_radius(
  self : PlayerRuntime,
  delta : Double,
) -> Double? {
  guard !self.vitals.dead &&
    self.inventory.snapshot().game_mode != "spectator" else {
    return None
  }
  let input = self.move_intent
  let longitudinal = input.forward != input.back
  let lateral = input.left != input.right
  let stride = input.stride(self.speed, delta)
  let reach = if longitudinal && lateral {
    stride * (2.0).sqrt()
  } else if longitudinal || lateral {
    stride
  } else {
    0.0
  }
  // At render distance zero a fence inside the sweep may depend on the first
  // cell beyond it. Load that neighbor before moving, never from a mesh query.
  let radius = self.entity_radius + reach + 1.0
  // Coasting still sweeps the hull. Keep the ordinary bound as well: a
  // changed waterway can end the ride before this frame's movement.
  if self.is_boating() {
    Some(radius.max(SKIFF_RADIUS + SKIFF_SPEED * delta))
  } else {
    Some(radius)
  }
}

///|
priv enum Posture {
  Standing
  Sneaking
  Constrained
}

///|
pub fn PlayerRuntime::is_sneaking(self : PlayerRuntime) -> Bool {
  self.posture is Sneaking
}

///|
pub fn PlayerRuntime::is_crouching(self : PlayerRuntime) -> Bool {
  !(self.posture is Standing)
}

///|
fn PlayerRuntime::crouched_height(self : PlayerRuntime) -> Double {
  self.entity_height * (1.5 / 1.8)
}

///|
pub fn PlayerRuntime::body_height(self : PlayerRuntime) -> Double {
  if self.is_crouching() { self.crouched_height() } else { self.entity_height }
}

///|
fn PlayerRuntime::refresh_posture(self : PlayerRuntime) -> Unit {
  let input = self.move_intent
  let standing = self.collider(height=self.entity_height)
  self.posture = if self.is_boating() || self.inventory.snapshot().game_mode == "spectator" {
    Standing
  } else if input.down && !input.up && !self.flying && !self.vitals.dead &&
    self.velocity_y == 0.0 && standing.ground_contact(self.position) is Some(_) &&
    !self.collider().in_water(self.position) {
    Sneaking
  } else if standing.blocks_standing(self.position, self.crouched_height()) {
    Constrained
  } else {
    Standing
  }
}

///|
/// Move the player with collision resolution for solid blocks, applying
/// gravity and jumping for non-spectator game modes.
fn PlayerRuntime::move_player(
  self : PlayerRuntime,
  game_mode : String,
  delta : Double,
) -> PlayerMotion {
  let position = self.position
  let input = self.move_intent
  let velocity_y = self.velocity_y
  let collider = self.collider()
  let forward = [@math.cos(self.yaw), 0.0, @math.sin(self.yaw)]
  let right = [-forward[2], 0.0, forward[0]]
  let sneaking = self.is_sneaking()
  let in_water = !sneaking && collider.in_water(position)
  let low_stride = self.is_crouching() && !self.flying && !in_water
  let velocity = if low_stride {
    self.speed * delta * 0.3
  } else if in_water {
    input.stride(self.speed, delta) * 0.45
  } else {
    input.stride(self.speed, delta)
  }
  let mut dx = 0.0
  let mut dz = 0.0
  if input.forward {
    dx = dx + forward[0] * velocity
    dz = dz + forward[2] * velocity
  }
  if input.back {
    dx = dx - forward[0] * velocity
    dz = dz - forward[2] * velocity
  }
  if input.left {
    dx = dx - right[0] * velocity
    dz = dz - right[2] * velocity
  }
  if input.right {
    dx = dx + right[0] * velocity
    dz = dz + right[2] * velocity
  }
  let dy = if input.up {
    velocity
  } else if input.down {
    -velocity
  } else {
    0.0
  }
  if game_mode == "spectator" {
    return resting_motion([position[0] + dx, position[1] + dy, position[2] + dz])
  }
  let can_climb = !self.flying && !sneaking && !in_water
  let initial_ladder = if can_climb { collider.ladder_contact(position) } else { None }
  let horizontal = if sneaking {
    collider.sneak_horizontal(position, dx, dz)
  } else if can_climb && initial_ladder is None && !input.up &&
    velocity_y == 0.0 && (dx != 0.0 || dz != 0.0) &&
    collider.ground_contact(position) is Some(_) {
    collider.walk_horizontal(position, dx, dz)
  } else if !input.up && velocity > LADDER_SLIDE_SPEED * delta &&
    initial_ladder is Some(contact) && contact.outward(dx, dz) > 0.0 {
    // Ease off the lip at climbing pace. A full walking step can clear
    // both the ladder and the player's entire reach in a single frame.
    let scale = LADDER_SLIDE_SPEED * delta / velocity
    collider.move_horizontal(position, dx * scale, dz * scale)
  } else {
    collider.move_horizontal(position, dx, dz)
  }
  let (x, y, z) = (horizontal[0], horizontal[1], horizontal[2])
  let min_y = self.world_min_y.to_double() - 1.0
  if self.flying {
    let (flight_y, _) = collider.move_axis(horizontal, 1, dy)
    return resting_motion([x, flight_y.max(min_y), z])
  }
  let ladder = if can_climb && (x != position[0] || z != position[2]) {
    collider.ladder_contact(horizontal)
  } else {
    initial_ladder
  }
  // A jump uses support at takeoff; walking off a ledge loses support immediately.
  let jump_input = input.up && !in_water && !(ladder is Some(Rungs(_, ..)))
  let footing = if jump_input { position } else { horizontal }
  let grounded = sneaking ||
    (velocity_y == 0.0 && collider.ground_contact(footing) is Some(_))
  let jumped = jump_input && grounded
  let vy = if in_water {
    if input.up {
      WATER_JUMP_SPEED
    } else if input.down {
      -WATER_TERMINAL_VELOCITY
    } else {
      (velocity_y - WATER_GRAVITY * delta).max(-WATER_TERMINAL_VELOCITY)
    }
  } else if ladder is Some(Rungs(_, ..) as contact) {
    if input.down && !input.up {
      0.0
    } else if input.up || contact.outward(dx, dz) < 0.0 {
      LADDER_CLIMB_SPEED
    } else if grounded {
      0.0
    } else {
      -LADDER_SLIDE_SPEED
    }
  } else if jumped {
    JUMP_SPEED
  } else if grounded {
    0.0
  } else {
    (velocity_y - GRAVITY * delta).max(-TERMINAL_VELOCITY)
  }
  let (resolved_y, contact) = collider.move_axis(horizontal, 1, vy * delta)
  // Only the unobstructed part of a fall can meet a rung. Apply the slower
  // slide to the remaining time, never to the distance above the ladder.
  let catch_y = if can_climb && vy < -LADDER_SLIDE_SPEED && resolved_y < y.floor() &&
    collider.ladder_contact(horizontal, feet=resolved_y) is Some(Rungs(_, top~)) {
    let remaining = delta - (y - top) / -vy
    Some(top - LADDER_SLIDE_SPEED * remaining)
  } else {
    None
  }
  let blocked = contact is Some(_) && catch_y.map_or(true, end => end <= resolved_y)
  // A ceiling flush with the head prevents takeoff, including its hunger cost.
  let pinned = jumped && blocked && resolved_y == y
  let on_ground = (vy < 0.0 && blocked) || (vy == 0.0 && grounded) ||
    (pinned && collider.ground_contact(horizontal) is Some(_))
  let next_y = catch_y.map_or(resolved_y, end => end.max(resolved_y))
  let next = [x, next_y.max(min_y), z]
  // Preserve the original height through contact. Reconstructing it from a
  // rounded distance each frame can lose a damage point when crossing Y=0.
  let fall_start_y = if vy >= 0.0 ||
    !in_survival_mode(game_mode) ||
    ladder is Some(Rungs(_, ..)) || catch_y is Some(_) ||
    in_water ||
    collider.in_water(next) {
    None
  } else {
    Some(self.fall_start_y.unwrap_or(y))
  }
  {
    position: next,
    velocity_y: if blocked {
      0.0
    } else if catch_y is Some(_) {
      -LADDER_SLIDE_SPEED
    } else {
      vy
    },
    on_ground,
    fall_start_y,
    jumped: jumped && !pinned,
    pace: if x == position[0] && z == position[2] {
      Idle
    } else if !low_stride && input.sprinting() {
      Sprint
    } else {
      Walk
    },
  }
}
