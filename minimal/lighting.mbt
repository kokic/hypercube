///|
pub struct Lighting {
  direction : Array[Double]
  matrix : @ffi.Float32Array
}

///|
/// Fit a fixed-direction light camera to the scene, independently of the viewer.
#export_name("sceneLighting")
pub fn scene_lighting(bounds : Array[Double]) -> Lighting {
  let direction = [-0.6, 1.0, 0.7]
  let length = (direction[0] * direction[0] +
  direction[1] * direction[1] +
  direction[2] * direction[2]).sqrt()
  for i in 0..<3 {
    direction[i] /= length
  }
  let center : FixedArray[Double] = [
    (bounds[0] + bounds[3]) * 0.5,
    (bounds[1] + bounds[4]) * 0.5,
    (bounds[2] + bounds[5]) * 0.5,
  ]
  let dx = bounds[3] - bounds[0]
  let dy = bounds[4] - bounds[1]
  let dz = bounds[5] - bounds[2]
  let radius = (dx * dx + dy * dy + dz * dz).sqrt().max(1.0) * 0.5 + 2.0
  let distance = radius + 10.0
  let eye : FixedArray[Double] = [
    center[0] + direction[0] * distance,
    center[1] + direction[1] * distance,
    center[2] + direction[2] * distance,
  ]
  let view = @camera.mat4_look_at(
    @camera.mat4_create(),
    eye,
    center,
    @camera.up_vector,
  )
  let projection = @camera.mat4_ortho(
    @camera.mat4_create(),
    -radius,
    radius,
    -radius,
    radius,
    1.0,
    distance + radius,
  )
  {
    direction,
    matrix: @camera.mat4_mul(@camera.mat4_create(), projection, view),
  }
}
