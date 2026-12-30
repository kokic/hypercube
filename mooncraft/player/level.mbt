///|
pub const PLAYER_EYE_HEIGHT : Double = 1.65

///|
pub const DEFAULT_RAYCAST_MAX_DISTANCE : Double = 10.0

///|
pub const DEFAULT_RAYCAST_STEP : Double = 0.05

///|
pub fn PlayerRuntime::seated_hip_height(self : PlayerRuntime) -> Double {
  // The axis of the four-pixel thigh sits two pixels above the bench.
  SKIFF_SEAT + 2.0 * self.entity_height / 32.0
}

///|
pub fn PlayerRuntime::eye_height(self : PlayerRuntime) -> Double {
  if self.is_boating() {
    let standing_hip = 12.0 * self.entity_height / 32.0
    PLAYER_EYE_HEIGHT + self.seated_hip_height() - standing_hip
  } else {
    PLAYER_EYE_HEIGHT
  }
}

///|
pub fn PlayerRuntime::crosshair_block(
  player : PlayerRuntime,
  chunk_map~ : @hashmap.HashMap[String, Array[UInt32]],
  chunk_size~ : Int32,
  raycast_max_distance~ : Double = DEFAULT_RAYCAST_MAX_DISTANCE,
) -> @schema.BlockPos? {
  @level.crosshair_block(
    chunk_map~,
    chunk_size~,
    player_position=player.position(),
    player_eye_height=player.eye_height(),
    player_yaw=player.yaw(),
    player_pitch=player.pitch(),
    raycast_max_distance~,
  )
}
