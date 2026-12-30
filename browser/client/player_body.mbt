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
  let phase = self.phase + cycle * distance / @player.gait_cycle_length(speed)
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
fn third_person_arm(
  action : HandAction?,
  rest : Double,
  aim : Double,
) -> (Double, Double) {
  guard action is Some(active) else { return (rest, 0.0) }
  let reach = active.reach()
  let sweep = @math.cos(@math.PI * active.progress)
  // The arm hangs down along -Y. Negative pitch lifts it towards +Z;
  // positive yaw brings the right hand in towards the face.
  let (lift, turn) = match active.kind {
    Strike => (1.55 + 1.2 * sweep + 0.5 * aim, 0.16 - 0.2 * sweep)
    Place => (1.5 + 0.55 * aim, 0.2)
    Eat => (1.62 + 0.08 * active.bite(), 0.56)
    Bucket => (1.25 - 0.42 * sweep + 0.4 * aim, 0.14)
    Tool => (1.32 + 0.85 * sweep + 0.45 * aim, 0.22)
  }
  (rest - (rest + lift) * reach, turn * reach)
}

///|
fn item_mount(
  offset : Array[Double],
  yaw : Double,
  pitch : Double,
  size : Double,
) -> @ffi.Float32Array {
  @camera.mat4_from_trs(
    @camera.mat4_create(),
    offset,
    @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], yaw, pitch),
    [size, size, size],
  )
}

///|
/// Include the half-pixel outer skin on the eight-pixel head.
fn player_head_half(player : @player.PlayerRuntime) -> Double {
  4.5 * player.entity_height / 32.0
}

///|
/// As the head tilts, bend the knees enough to keep its upper corner
/// inside the crouched body.
fn crouched_head_height(player : @player.PlayerRuntime) -> Double {
  let pitch = player.pitch()
  let crown = player_head_half(player) * (@math.cos(pitch) + @math.sin(pitch).abs())
  player.body_height() - crown
}

///|
fn SceneRenderer::prepare_player(
  self : SceneRenderer,
  game : GameRuntime,
  hand : FirstPersonRenderer,
  camera_position : FixedArray[Double],
  draw_item : (HeldMesh, @ffi.Float32Array, Float, Double) -> Unit,
) -> Array[@gltf.CutoutPrimitive] {
  guard self.skin is Some(texture) else { return [] }
  let player = game.player_runtime
  let seated = player.is_boating()
  let gait = if seated { PlayerGait::standing() } else { game.gait }
  let swing = @math.sin(gait.phase) * gait.amplitude
  let scale = player.entity_height / 32.0
  // Lean from the hips, keeping the neck on the eye ray's vertical axis.
  let crouching = player.is_crouching()
  let lean = if crouching { 0.4 } else { 0.0 }
  let hip_z = -12.0 * @math.sin(lean)
  let neck = 12.0 * @math.cos(lean)
  let hip = if seated {
    player.seated_hip_height() / scale
  } else if crouching {
    crouched_head_height(player) / scale - 4.0 - neck
  } else {
    // The supporting foot is the lower edge of a rotated box, not the
    // projection of its centre. Keep that edge on the collision floor.
    12.0 * @math.cos(swing) + 2.0 * @math.sin(swing).abs()
  }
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
    z : Double,
    pitch : Double,
    turn : Double,
  ) -> @gltf.CutoutPrimitive {
    let joint = @camera.mat4_from_trs(
      @camera.mat4_create(),
      [x, hip + y, z],
      @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], turn, pitch),
      [1.0, 1.0, 1.0],
    )
    { primitive, model: @camera.mat4_mul(joint, root, joint), texture }
  }
  let mesh = self.mesh
  let torso = part(mesh.torso, 0.0, 0.0, hip_z, lean, 0.0)
  if seated {
    // Reach in towards the lap, with the heels just above the floorboards.
    return [
      torso,
      part(mesh.head, 0.0, 16.0, 0.0, -player.pitch(), 0.0),
      part(mesh.left_arm, 6.0, 10.0, 0.0, -0.78, -0.22),
      part(mesh.right_arm, -6.0, 10.0, 0.0, -0.78, 0.22),
      part(mesh.left_leg.straight, 2.0, 0.0, -2.0, -1.29, 0.0),
      part(mesh.right_leg.straight, -2.0, 0.0, -2.0, -1.29, 0.0),
    ]
  }
  fn draw_equipment(
    item : HeldMesh,
    joint : @gltf.CutoutPrimitive,
    mount : @ffi.Float32Array,
  ) -> Unit {
    let model = @camera.mat4_mul(mount, joint.model, mount)
    let m = model.values()
    let light = self.entities.sample_light.map_or(1.0F, sample => {
      sample(m[12], m[13], m[14])
    })
    let dx = m[12] - camera_position[0]
    let dy = m[13] - camera_position[1]
    let dz = m[14] - camera_position[2]
    draw_item(item, model, light, dx * dx + dy * dy + dz * dz)
  }
  if player.inventory_snapshot().belt_lantern is Some(lantern) {
    // The rim touches the left rear waist, inboard of the swinging arm and
    // above the rotating leg. The shield is carried on the right.
    let mount = item_mount([2.1, 3.2, -3.48], 0.0, 0.0, 4.4)
    draw_equipment(hand.item_mesh(lantern.stack.target), torso, mount)
  }
  let target = game.displayed_item()
  let rest = if target is Some(_) { 0.4 * swing - 0.3 } else { 0.8 * swing }
  let guarding = player.is_guarding()
  let (pitch, turn) = if guarding {
    (-1.42, 0.46)
  } else {
    third_person_arm(game.hand_action, rest, player.pitch())
  }
  let shoulder_y = 10.0 * @math.cos(lean)
  let shoulder_z = -2.0 * @math.sin(lean)
  let arm = part(mesh.right_arm, -6.0, shoulder_y, shoulder_z, pitch, turn)
  if target is Some(target) {
    let item = hand.item_mesh(target, held_by=game)
    let grip = if guarding {
      // Cancel the raised arm's pitch to keep the shield upright past the fist.
      item_mount([0.0, -10.65, 0.0], 0.0, -pitch, 13.0)
    } else if target.is_shield() {
      item_mount([-2.65, -8.0, 0.0], -@math.PI / 2.0, 0.0, 13.0)
    } else {
      // The palm ends 2.25 skin pixels in front of the arm axis. Thin sprites
      // must meet it at their centre strip, not at a transparent outer edge.
      match item.model {
        Generated => item_mount([0.0, -8.0, 2.5], -1.05, 0.0, 9.0)
        BlockModel | Orientable => item_mount([0.0, -8.0, 4.5], @math.PI, 0.0, 5.5)
      }
    }
    draw_equipment(item, arm, grip)
  }
  let parts = [
    torso,
    part(mesh.head, 0.0, neck + 4.0, 0.0, -player.pitch(), gait.turn),
    part(mesh.left_arm, 6.0, shoulder_y, shoulder_z, -0.8 * swing, 0.0),
    arm,
  ]
  fn add_leg(leg : PlayerLeg, x : Double, stride : Double, lift : Double) -> Unit {
    guard crouching else {
      parts.push(part(leg.straight, x, 0.0, 0.0, stride, 0.0))
      return
    }
    // Solve the thigh angle from the height of the supporting sole. The
    // other foot lifts as it swings forward, without raising the head.
    let shin = 0.3 + stride
    let knee = 6.0 * @math.cos(shin) + 2.0 * @math.sin(shin).abs() + lift.max(0.0)
    let thigh = -@math.acos(((hip - knee) / 6.0).clamp(min=-1.0, max=1.0))
    let knee_z = hip_z - 6.0 * @math.sin(thigh)
    parts.push(part(leg.thigh, x, 0.0, hip_z, thigh, 0.0))
    parts.push(part(leg.shin, x, knee - hip, knee_z, shin, 0.0))
  }
  let lift = -@math.cos(gait.phase) * gait.amplitude
  add_leg(mesh.left_leg, 2.0, swing, lift)
  add_leg(mesh.right_leg, -2.0, -swing, -lift)
  parts
}
