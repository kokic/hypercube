///|
pub let up_vector : FixedArray[Double] = [0.0, 1.0, 0.0]

///|
#export_name("mcCameraFromYawPitchInto")
pub fn camera_from_yaw_pitch_into(
  position : FixedArray[Double],
  direction : FixedArray[Double],
  center : FixedArray[Double],
  px : Double,
  py : Double,
  pz : Double,
  yaw : Double,
  pitch : Double,
) -> Unit {
  let cos_pitch = @math.cos(pitch)
  let dir_x = @math.cos(yaw) * cos_pitch
  let dir_y = @math.sin(pitch)
  let dir_z = @math.sin(yaw) * cos_pitch
  position[0] = px
  position[1] = py
  position[2] = pz
  direction[0] = dir_x
  direction[1] = dir_y
  direction[2] = dir_z
  center[0] = px + dir_x
  center[1] = py + dir_y
  center[2] = pz + dir_z
}

///|
pub struct Camera {
  position : FixedArray[Double]
  direction : FixedArray[Double]
  center : FixedArray[Double]
}

///|
/// Build camera basis from position and yaw/pitch.
pub fn camera_from_yaw_pitch(
  position : FixedArray[Double],
  yaw : Double,
  pitch : Double,
) -> Camera {
  let direction : FixedArray[Double] = [0.0, 0.0, 0.0]
  let center : FixedArray[Double] = [0.0, 0.0, 0.0]
  camera_from_yaw_pitch_into(
    position,
    direction,
    center,
    position[0],
    position[1],
    position[2],
    yaw,
    pitch,
  )
  { position, direction, center, }
}
