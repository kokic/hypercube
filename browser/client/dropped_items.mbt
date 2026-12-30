///|
fn GameRuntime::render_dropped_items(
  self : GameRuntime,
  hand : FirstPersonRenderer,
  camera : @camera.Camera,
  fog_far : Double,
  sample_light : (Double, Double, Double) -> Float,
  draw : (HeldMesh, @ffi.Float32Array, Float, Double) -> Unit,
) -> Unit {
  let eye = camera.position
  let forward = camera.direction
  let far_squared = fog_far * fog_far
  let turn = self.world.day_ticks() * (2.0 * @math.PI / 120.0)
  for drop in self.dropped_items {
    let dx = drop.x - eye[0]
    let dz = drop.z - eye[2]
    let horizontal = dx * dx + dz * dz
    if horizontal >= far_squared {
      continue
    }
    let item = hand.item_mesh(drop.stack.target)
    let scale = if item.model is Generated { 0.5 } else { 0.25 }
    let yaw = turn + drop.x + 2.0 * drop.z
    // Physics tracks the base; the shared mesh is centred at its origin.
    let y = drop.y + scale * 0.5 + 0.08 + 0.05 * @math.sin(2.0 * yaw)
    let dy = y - eye[1]
    let distance_squared = horizontal + dy * dy
    if distance_squared >= far_squared ||
      dx * forward[0] + dy * forward[1] + dz * forward[2] < -scale {
      continue
    }
    let model = @camera.mat4_from_trs(
      @camera.mat4_create(),
      [drop.x, y, drop.z],
      @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], yaw, 0.0),
      [scale, scale, scale],
    )
    draw(item, model, sample_light(drop.x, y, drop.z), distance_squared)
  }
}
