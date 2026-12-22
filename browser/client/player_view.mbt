///|
pub struct OutlineTarget {
  pos : Array[Int32]
  internalId : UInt32
}

///|
pub struct PlayerView {
  camera : @camera.Camera
  underwater : Bool
  outline : OutlineTarget?
}

///|
const INTERACTION_DISTANCE : Double = 10.0

///|
const BLUEPRINT_PLACEMENT_DISTANCE : Double = 8.0

///|
fn GameRuntime::player_camera(self : GameRuntime) -> @camera.Camera {
  let position = self.player_runtime.position()
  position[1] += @player.PLAYER_EYE_HEIGHT
  @camera.camera_from_yaw_pitch(
    position,
    self.player_runtime.yaw(),
    self.player_runtime.pitch(),
  )
}

///|
fn GameRuntime::raycast(
  self : GameRuntime,
  camera : @camera.Camera,
  distance? : Double = INTERACTION_DISTANCE,
  include_liquid? : Bool = false,
) -> @level.RaycastResult? {
  @level.raycast_blocks(
    self.chunk_runtime.chunk_map(),
    self.chunk_runtime.chunk_size,
    camera.position,
    camera.direction,
    distance,
    @schema.AIR_ID,
    include_liquid,
  )
}

///|
fn GameRuntime::outline_target(
  self : GameRuntime,
  camera : @camera.Camera,
) -> OutlineTarget? {
  guard self.raycast(camera) is Some(hit) else { None }
  guard @level.get_block_id(
      self.chunk_runtime.chunk_map(),
      self.chunk_runtime.chunk_size,
      hit.block[0],
      hit.block[1],
      hit.block[2],
    )
    is Some(id) &&
    id != @schema.AIR_ID else {
    None
  }
  guard @block.get_render_block_by_internal_id(@block.render_registry, id)
    is Some(render_block) &&
    render_block.block.selectable else {
    None
  }
  Some({ pos: hit.block, internalId: id, })
}

///|
fn GameRuntime::player_view(self : GameRuntime) -> PlayerView {
  let camera = self.player_camera()
  {
    camera,
    underwater: @level.is_water_at(
      self.chunk_runtime.chunk_map(),
      self.chunk_runtime.chunk_size,
      camera.position[0].floor().to_int(),
      camera.position[1].floor().to_int(),
      camera.position[2].floor().to_int(),
    ),
    outline: self.outline_target(camera),
  }
}
