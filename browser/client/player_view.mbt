///|
pub struct OutlineTarget {
  pos : FixedArray[Int32]
  internalId : UInt32
}

///|
pub struct PlayerView {
  camera : @camera.Camera
  showLocalPlayer : Bool
  underwater : Bool
  outline : OutlineTarget?
}

///|
const INTERACTION_DISTANCE : Double = 10.0

///|
const BLUEPRINT_PLACEMENT_DISTANCE : Double = 8.0

///|
fn GameRuntime::player_eye(self : GameRuntime) -> FixedArray[Double] {
  let position = self.player_runtime.position()
  [position[0], position[1] + @player.PLAYER_EYE_HEIGHT, position[2]]
}

///|
fn GameRuntime::player_camera(self : GameRuntime) -> @camera.Camera {
  @camera.camera_from_yaw_pitch(
    self.player_eye(),
    self.player_runtime.yaw(),
    self.player_runtime.pitch(),
  )
}

///|
fn GameRuntime::raycast(
  self : GameRuntime,
  camera : @camera.Camera,
  distance~ : Double = INTERACTION_DISTANCE,
  held~ : @item.UseTarget? = None,
) -> @level.RaycastResult? {
  @level.raycast_blocks(
    self.chunk_runtime.chunk_map(),
    self.chunk_runtime.chunk_size,
    camera.position,
    camera.direction,
    distance,
    @schema.AIR_ID,
    held.map_or(false, @item.UseTarget::includes_liquid),
  )
}

///|
priv enum Perspective {
  FirstPerson
  RearView(Double)
  FrontView(Double)
}

///|
fn GameRuntime::toggle_perspective(self : GameRuntime) -> Unit {
  guard self.player_runtime.inventory_snapshot().game_mode != "spectator" else {
    return
  }
  self.perspective = match self.perspective {
    FirstPerson => RearView(1.0)
    RearView(_) => FrontView(1.0)
    FrontView(_) => FirstPerson
  }
}

///|
/// Only the render camera orbits. Movement, selection and reach use the eyes.
fn GameRuntime::follow_player(
  self : GameRuntime,
  eye : @camera.Camera,
  target : @level.RaycastResult?,
  delta : Double,
  clearance : Double,
) -> (@camera.Camera, Bool) {
  let (front, previous) = match self.perspective {
    FirstPerson => return (eye, false)
    RearView(travel) => (false, travel)
    FrontView(travel) => (true, travel)
  }
  let player = self.player_runtime
  let origin = eye.position
  let yaw = player.yaw()
  let x = @math.cos(yaw)
  let z = @math.sin(yaw)
  let cos_pitch = @math.cos(player.pitch())
  let sin_pitch = eye.direction[1]
  let height = player.entity_height
  let reach = if front { height * 2.25 } else { height * 3.25 }
  let vertical = if front { sin_pitch * reach } else { -sin_pitch * reach }
  // A downward boom must pass outside the legs before it reaches the floor.
  let horizontal = (cos_pitch * reach).max(
    -vertical * player.entity_radius * 2.0 / @player.PLAYER_EYE_HEIGHT,
  )
  fn place(
    along : Double,
    dy : Double,
    side : Double,
  ) -> (FixedArray[Double], Double) {
    let offset : FixedArray[Double] = [
      x * along - z * side,
      dy,
      z * along + x * side,
    ]
    let travel = @level.camera_travel(
      self.chunk_runtime.chunk_map(),
      self.chunk_runtime.chunk_size,
      origin,
      offset,
      clearance,
    )
    let position : FixedArray[Double] = [
      origin[0] + offset[0] * travel,
      origin[1] + offset[1] * travel,
      origin[2] + offset[2] * travel,
    ]
    (position, travel)
  }

  // Test near-plane clearance against the body, not the reticle ray.
  fn clears_body(position : FixedArray[Double]) -> Bool {
    let dx = position[0] - origin[0]
    let dz = position[2] - origin[2]
    let y = position[1] - origin[1] + @player.PLAYER_EYE_HEIGHT
    let margin = player.entity_radius + clearance
    dx * dx + dz * dz > margin * margin ||
    y > height + clearance ||
    y < -clearance
  }

  fn rear_camera(position : FixedArray[Double]) -> (@camera.Camera, Double) {
    let aim = target.map_or(INTERACTION_DISTANCE, hit => hit.distance)
    let dx = origin[0] - position[0] + eye.direction[0] * aim
    let dy = origin[1] - position[1] + sin_pitch * aim
    let dz = origin[2] - position[2] + eye.direction[2] * aim
    let lateral_sq = dx * dx + dz * dz
    let distance = (lateral_sq + dy * dy).sqrt()
    guard distance > 0.0 else { return (eye, 0.0) }
    let camera = @camera.camera_from_yaw_pitch(
      position,
      @math.atan2(dz, dx),
      @math.atan2(dy, lateral_sq.sqrt()),
    )
    (camera, distance)
  }

  fn shoulder() -> (FixedArray[Double], Double) {
    let side = height * cos_pitch
    let lift = height * 0.45
    let wide = place(-horizontal, vertical + lift, side)
    let (_, fraction) = wide
    guard fraction * reach < height else { return wide }
    // In a corridor, retain the available shoulder clearance at half reach
    // rather than centring the reticle on the back of the head.
    let limit = 0.5
    let (narrow, swept) = place(
      -horizontal * limit,
      vertical * limit + lift * fraction,
      side * fraction,
    )
    let travel = swept * limit
    if travel > fraction && (clears_body(narrow) || !clears_body(wide.0)) {
      (narrow, travel)
    } else {
      wide
    }
  }

  fn rear_boom() -> (FixedArray[Double], Double) {
    let (position, travel) = shoulder()
    guard target is Some(_) else { return (position, travel) }
    let (camera, distance) = rear_camera(position)
    guard self.raycast(camera, distance=distance - 0.0001) is Some(_) else {
      return (position, travel)
    }
    // An overhang can block the shoulder's sightline but not the eye ray.
    let (center, fraction) = place(-cos_pitch * reach, vertical, 0.0)
    if clears_body(center) || !clears_body(position) {
      (center, fraction)
    } else {
      (position, travel)
    }
  }

  // Choose the route at its collision limit, independently of the previous
  // frame. Otherwise extending the shoulder can repeatedly switch routes.
  let (end, maximum) = if front {
    place(horizontal, vertical, 0.0)
  } else {
    rear_boom()
  }
  let travel = maximum.min(previous + delta * 4.0)
  let position : FixedArray[Double] = if travel < maximum {
    let scale = travel / maximum
    [
      origin[0] + (end[0] - origin[0]) * scale,
      origin[1] + (end[1] - origin[1]) * scale,
      origin[2] + (end[2] - origin[2]) * scale,
    ]
  } else {
    end
  }
  let camera = if front {
    // Frame the body midpoint at full extension. As the boom retracts,
    // the focus moves back toward the eyes without flipping the camera.
    let drop = @player.PLAYER_EYE_HEIGHT - height * 0.5
    let pitch = @math.atan2(-vertical - drop, horizontal)
    @camera.camera_from_yaw_pitch(position, yaw + @math.PI, pitch)
  } else {
    rear_camera(position).0
  }
  self.perspective = if front { FrontView(travel) } else { RearView(travel) }
  (camera, clears_body(camera.position))
}

///|
fn GameRuntime::player_view(
  self : GameRuntime,
  delta : Double,
  clearance : Double,
) -> PlayerView {
  let eye = self.player_camera()
  let inventory = self.player_runtime.inventory_snapshot()
  let target = self.raycast(eye, held=inventory.held_item())
  let (camera, show_local_player) = if inventory.game_mode == "spectator" {
    (eye, false)
  } else {
    self.follow_player(eye, target, delta, clearance)
  }
  {
    camera,
    showLocalPlayer: show_local_player,
    underwater: @level.is_water_at(
      self.chunk_runtime.chunk_map(),
      self.chunk_runtime.chunk_size,
      camera.position[0].floor().to_int(),
      camera.position[1].floor().to_int(),
      camera.position[2].floor().to_int(),
    ),
    outline: target.map(hit => OutlineTarget::{
      pos: FixedArray::from_array(hit.block),
      internalId: hit.internal_id,
    }),
  }
}
