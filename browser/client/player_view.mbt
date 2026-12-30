///|
pub struct OutlineTarget {
  pos : FixedArray[Int32]
  internalId : UInt32
}

///|
pub struct MiningView {
  surface : @chunk.BlockSurface
  texture : String
}

///|
fn GameRuntime::current_mining(self : GameRuntime) -> MiningProgress? {
  guard self.mining is Held(Some(work)) else { None }
  let chunks = self.chunk_runtime
  let { x, y, z } = work.hit.block
  // Growth can replace this cell after the mining step in the same tick.
  guard @level.get_block_id(chunks.chunk_map(), chunks.chunk_size, x, y, z) ==
    Some(work.hit.internal_id) else { None }
  Some(work)
}

///|
fn GameRuntime::mining_view(
  self : GameRuntime,
  work : MiningProgress,
  previous : @chunk.BlockSurface?,
) -> MiningView? {
  guard self.chunk_runtime.block_surface(work.hit.block, previous)
    is Some(surface) else { None }
  let stages = @block.mining_textures
  let stage = (work.progress * stages.length().to_double()).to_int()
  Some({ surface, texture: stages[stage] })
}

///|
pub struct PlayerView {
  camera : @camera.Camera
  showLocalPlayer : Bool
  underwater : Bool
  outline : OutlineTarget?
  mining : MiningView?
}

///|
const INTERACTION_DISTANCE : Double = 10.0

///|
const BLUEPRINT_PLACEMENT_DISTANCE : Double = 8.0

///|
fn GameRuntime::player_eye(self : GameRuntime) -> FixedArray[Double] {
  let player = self.player_runtime
  let position = player.position()
  [position[0], position[1] + player.eye_height(), position[2]]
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
  target_distance : Double?,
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
  let seated = player.is_boating()
  let eye_height = player.eye_height()
  let rise = if front { sin_pitch * reach } else { -sin_pitch * reach }
  // The hull stays visible even when the camera retracts into the rider.
  // Keep the entire sweep above its raised bow, including near-plane corners.
  let vertical = if seated {
    rise.max(SKIFF_BOW_HEIGHT + clearance - eye_height)
  } else {
    rise
  }
  let horizontal = if seated {
    (reach * reach - vertical * vertical).max(0.0).sqrt()
  } else {
    // A downward boom must pass outside the legs before it reaches the floor.
    (cos_pitch * reach).max(-vertical * player.entity_radius * 2.0 / eye_height)
  }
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
    let y = position[1] - origin[1] + eye_height
    // Account for the rider's extended legs, not just the standing torso.
    let body_radius = if seated { 12.0 * height / 32.0 } else { player.entity_radius }
    let margin = body_radius + clearance
    dx * dx + dz * dz > margin * margin ||
    y > height + clearance ||
    y < -clearance
  }

  fn rear_camera(position : FixedArray[Double]) -> (@camera.Camera, Double) {
    let aim = if seated {
      @player.SKIFF_RADIUS
    } else {
      target_distance.unwrap_or(INTERACTION_DISTANCE)
    }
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
    guard target_distance is Some(_) else { return (position, travel) }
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
    // Look back along the boom, including its leg clearance at steep angles.
    // Travel only scales this vector; even at zero travel its heading is defined.
    let pitch = @math.atan2(-vertical, horizontal)
    @camera.camera_from_yaw_pitch(position, yaw + @math.PI, pitch)
  } else {
    rear_camera(position).0
  }
  self.perspective = if front { FrontView(travel) } else { RearView(travel) }
  (camera, clears_body(camera.position))
}

///|
fn GameRuntime::aimed_block(
  self : GameRuntime,
  eye : @camera.Camera,
  inventory : @player.PlayerInventorySnapshot,
  mining : MiningProgress?,
) -> @level.RaycastResult? {
  // While steering, use packs the skiff rather than targeting a block.
  if self.player_runtime.is_boating() {
    None
  } else if mining is Some(work) {
    Some(work.hit)
  } else {
    self.raycast(eye, held=inventory.held_item())
  }
}

///|
fn GameRuntime::player_view(
  self : GameRuntime,
  delta : Double,
  clearance : Double,
  previous_surface : @chunk.BlockSurface?,
) -> PlayerView {
  let eye = self.player_camera()
  let inventory = self.player_runtime.inventory_snapshot()
  let mining = self.current_mining()
  let target = self.aimed_block(eye, inventory, mining)
  let (camera, show_local_player) = if inventory.game_mode == "spectator" {
    (eye, false)
  } else {
    // An active dig already resolved melee priority before the mobs moved.
    let distance = if mining is None && self.perspective is RearView(_) &&
      inventory.game_mode == "survival" && !self.player_runtime.is_boating() &&
      self.mob_runtime.melee_target(eye, target) is Some(body) {
      Some(body.distance)
    } else {
      target.map(hit => hit.distance)
    }
    self.follow_player(eye, distance, delta, clearance)
  }
  {
    camera,
    mining: mining.bind(work => self.mining_view(work, previous_surface)),
    showLocalPlayer: show_local_player,
    underwater: @level.is_water_at(
      self.chunk_runtime.chunk_map(),
      self.chunk_runtime.chunk_size,
      camera.position[0].floor().to_int(),
      camera.position[1].floor().to_int(),
      camera.position[2].floor().to_int(),
    ),
    outline: target.map(hit => OutlineTarget::{
      pos: [hit.block.x, hit.block.y, hit.block.z],
      internalId: hit.internal_id,
    }),
  }
}
