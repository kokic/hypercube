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
  Following(Double)
}

///|
fn GameRuntime::toggle_perspective(self : GameRuntime) -> Unit {
  guard self.player_runtime.inventory_snapshot().game_mode != "spectator" else {
    return
  }
  self.perspective = match self.perspective {
    FirstPerson => Following(1.0)
    Following(_) => FirstPerson
  }
}

///|
/// Only move the render camera. Aim and interaction reach stay at the eyes.
fn GameRuntime::follow_player(
  self : GameRuntime,
  eye : @camera.Camera,
  target : @level.RaycastResult?,
  extension : Double,
  clearance : Double,
) -> (@camera.Camera, Bool) {
  let player = self.player_runtime
  let aim = target.map_or(INTERACTION_DISTANCE, hit => hit.distance)
  // Leave ground behind the heels in frame, above the bottom hotbar.
  let back = player.entity_height * 3.5
  let forward = eye.direction
  let origin = eye.position
  let cos_pitch = @math.cos(player.pitch())
  fn place(lift : Double) -> (@camera.Camera, Double, Double) {
    let offset : FixedArray[Double] = [
      -forward[0] * back,
      lift - forward[1] * back,
      -forward[2] * back,
    ]
    let travel = @level.camera_travel(
      self.chunk_runtime.chunk_map(),
      self.chunk_runtime.chunk_size,
      origin,
      offset,
      clearance,
    ).min(extension)
    guard travel > 0.0 else { return (eye, 0.0, aim) }
    let position : FixedArray[Double] = [
      origin[0] + offset[0] * travel,
      origin[1] + offset[1] * travel,
      origin[2] + offset[2] * travel,
    ]
    // The raised camera looks at the exact eye-ray hit, not the block centre.
    let along = aim + back * travel
    let horizontal = along * cos_pitch
    let vertical = along * forward[1] - lift * travel
    let pitch = @math.atan2(vertical, horizontal)
    let camera = @camera.camera_from_yaw_pitch(position, player.yaw(), pitch)
    (camera, travel, (horizontal * horizontal + vertical * vertical).sqrt())
  }

  // Raise the boom progressively when looking down toward nearby ground.
  let down = (-forward[1]).max(0.0)
  let lift = player.entity_height * (1.0 / 3.0 + down * down)
  let (raised, fraction, distance) = place(lift)
  // A low overhang can block the raised sightline but not the player's ray.
  let (camera, travel) = if fraction > 0.0 &&
    self.raycast(raised, distance=distance - 0.0001) is Some(_) {
    let (aligned, travel, _) = place(0.0)
    (aligned, travel)
  } else {
    (raised, fraction)
  }
  self.perspective = Following(travel)
  let radius = player.entity_radius
  let margin = radius * 2.0 + clearance
  let behind = back * travel * cos_pitch
  let above = camera.position[1] - origin[1] + @player.PLAYER_EYE_HEIGHT -
    player.entity_height
  guard behind > margin || above > margin else { return (camera, false) }
  guard target is Some(_) else { return (camera, true) }
  // In the shared yaw plane, keep the sightline above the player's rounded
  // head. An eye-aligned camera behind the player would aim through it.
  let dy = camera.direction[1]
  let horizontal = (1.0 - dy * dy).sqrt()
  let head_clearance = (above + radius) * horizontal + behind * dy
  (camera, head_clearance > radius)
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
  let (camera, show_local_player) = match self.perspective {
    Following(previous) if inventory.game_mode != "spectator" => {
      // Obstructions pull in immediately; ease back out over a quarter second.
      let extension = previous + delta * 4.0
      self.follow_player(eye, target, extension, clearance)
    }
    _ => (eye, false)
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
