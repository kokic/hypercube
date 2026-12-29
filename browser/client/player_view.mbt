///|
pub struct OutlineTarget {
  pos : FixedArray[Int32]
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
  held~ : @player.HotbarSlot? = None,
) -> @level.RaycastResult? {
  @level.raycast_blocks(
    self.chunk_runtime.chunk_map(),
    self.chunk_runtime.chunk_size,
    camera.position,
    camera.direction,
    distance,
    @schema.AIR_ID,
    held.map_or(false, item => {
      @item.item_includes_liquid(item.name, item.category)
    }),
  )
}

///|
fn GameRuntime::player_view(self : GameRuntime) -> PlayerView {
  let camera = self.player_camera()
  let held = selected_slot(self.player_runtime.inventory_snapshot())
  let target = self.raycast(camera, held~)
  {
    camera,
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
