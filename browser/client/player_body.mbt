///|
priv struct PlayerGait {
  phase : Double
  amplitude : Double
  turn : Double
}

///|
fn PlayerGait::standing() -> PlayerGait {
  { phase: 0.0, amplitude: 0.0, turn: 0.0 }
}

///|
fn PlayerGait::advance(
  self : PlayerGait,
  before : Array[Double],
  player : @player.PlayerSnapshot,
  delta : Double,
) -> PlayerGait {
  guard delta > 0.0 else { return self }
  let dx = player.position[0] - before[0]
  let dz = player.position[2] - before[2]
  let distance = (dx * dx + dz * dz).sqrt()
  let ease = 1.0 - @math.exp(-16.0 * delta)
  guard player.on_ground && distance > 0.0 && !player.dead else {
    if self.amplitude < 0.001 && self.turn.abs() < 0.001 {
      return PlayerGait::standing()
    }
    return {
      phase: self.phase,
      amplitude: self.amplitude * (1.0 - ease),
      turn: self.turn * (1.0 - ease),
    }
  }
  // Use only resolved travel within this tick. Faster travel lengthens the
  // stride as well as increasing cadence, including on diagonal movement.
  let speed = distance / delta
  let cycle = 2.0 * @math.PI
  let phase = self.phase + cycle * distance / (1.45 + 0.30 * speed)
  let amplitude = 1.25 * speed / (10.0 + speed)
  let x = @math.cos(player.yaw)
  let z = @math.sin(player.yaw)
  let side = (dz * x - dx * z) / distance
  let turn = if dx * x + dz * z < -0.001 * distance { -side } else { side }
  {
    phase: phase % cycle,
    amplitude: self.amplitude + (amplitude - self.amplitude) * ease,
    turn: self.turn + (0.85 * turn - self.turn) * ease,
  }
}

///|
pub struct SceneRenderer {
  entities : @gltf.GltfRenderer
  priv mesh : PlayerMesh
  priv mut skin : @webgpu.Texture?
}

///|
fn SceneRenderer::new(entities : @gltf.GltfRenderer) -> SceneRenderer {
  let scene = SceneRenderer::{
    entities,
    mesh: PlayerMesh::new(entities),
    skin: None,
  }
  entities.load_texture("assets/images/entity/player.png", texture => {
    scene.skin = Some(texture)
  })
  scene
}

///|
fn SceneRenderer::player_parts(
  self : SceneRenderer,
  player : @player.PlayerRuntime,
  gait : PlayerGait,
) -> Array[@gltf.CutoutPrimitive] {
  guard self.skin is Some(texture) else { return [] }
  let swing = @math.sin(gait.phase) * gait.amplitude
  // The supporting foot is the lower edge of a rotated box, not the
  // projection of its centre. Keep that edge on the collision floor.
  let hip = 12.0 * @math.cos(swing) + 2.0 * @math.sin(swing).abs()
  let scale = player.entity_height / 32.0
  // Skin front is +Z. The head cancels the torso's lateral turn so its
  // forward axis remains the same as the player's +X-based aim ray.
  let yaw = @math.PI * 0.5 - player.yaw() - gait.turn
  let root = @camera.mat4_from_trs(
    @camera.mat4_create(),
    player.position(),
    @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], yaw, 0.0),
    [scale, scale, scale],
  )
  fn part(
    primitive : @gltf.GltfPrimitiveInstance,
    x : Double,
    y : Double,
    pitch : Double,
    turn : Double,
  ) -> @gltf.CutoutPrimitive {
    let joint = @camera.mat4_from_trs(
      @camera.mat4_create(),
      [x, hip + y, 0.0],
      @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], turn, pitch),
      [1.0, 1.0, 1.0],
    )
    { primitive, model: @camera.mat4_mul(joint, root, joint), texture }
  }
  let mesh = self.mesh
  [
    part(mesh.torso, 0.0, 0.0, 0.0, 0.0),
    part(mesh.head, 0.0, 16.0, -player.pitch(), gait.turn),
    part(mesh.left_arm, 6.0, 10.0, -0.8 * swing, 0.0),
    part(mesh.right_arm, -6.0, 10.0, 0.8 * swing, 0.0),
    part(mesh.left_leg, 2.0, 0.0, swing, 0.0),
    part(mesh.right_leg, -2.0, 0.0, -swing, 0.0),
  ]
}
