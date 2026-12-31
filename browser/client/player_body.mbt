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
priv struct SwimStroke {
  phase : Double
  weight : Double
  effort : Double
  rise : Double
  forward : Double
}

///|
fn advance_swim(
  previous : SwimStroke?,
  immersion : Double,
  travel : Double,
  forward : Double,
  dy : Double,
  delta : Double,
) -> SwimStroke {
  let last = previous.unwrap_or({
    phase: 0.0,
    weight: 0.0,
    effort: 0.0,
    rise: 0.0,
    forward: 0.0,
  })
  // Tread slowly at rest. Only resolved travel can accelerate the stroke;
  // pushing into a wall or a ceiling doesn't count.
  let ease = 1.0 - @math.exp(-12.0 * delta)
  let scale = travel + 2.0 * delta
  let effort = last.effort + (travel / scale - last.effort) * ease
  let cycle = 2.0 * @math.PI
  {
    phase: (last.phase + cycle * (0.42 + 0.87 * effort) * delta) % cycle,
    weight: (last.weight + (1.0 - last.weight) * ease).min(2.0 * immersion),
    effort,
    rise: last.rise + (dy / scale - last.rise) * ease,
    forward: last.forward + (forward / scale - last.forward) * ease,
  }
}

///|
priv struct ArmPose {
  pitch : Double
  turn : Double
}

///|
fn SwimStroke::paddle(self : SwimStroke, side : Double) -> ArmPose {
  // Sweep out on the pull, then recover close to the body. Stagger the
  // shoulders so one hand can still pull while the other uses an item.
  let reach = 0.78 + 0.36 * self.rise + 0.22 * self.forward
  let arc = (0.18 + 0.53 * self.effort).min(reach - 0.14)
  let pull = arc * side * @math.cos(self.phase)
  let spread = 0.63 + 0.37 * side * @math.sin(self.phase)
  { pitch: -self.weight * (reach + pull), turn: self.weight * side * spread }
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
  rest : ArmPose,
  aim : Double,
) -> ArmPose {
  guard action is Some(active) else { return rest }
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
  {
    pitch: rest.pitch - (rest.pitch + lift) * reach,
    turn: rest.turn + (turn - rest.turn) * reach,
  }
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
const BOW_INSET : Double = 2.0

///|
const BOW_REACH : Double = 8.75

///|
const BOW_HEIGHT : Double = 2.5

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
  let swim = if seated { None } else { game.swim }
  let gait = if seated {
    PlayerGait::standing()
  } else if swim is Some(stroke) {
    PlayerGait::{
      phase: stroke.phase,
      amplitude: stroke.weight * (0.14 + 0.3 * stroke.effort),
      turn: 0.0,
    }
  } else {
    game.gait
  }
  let swing = @math.sin(gait.phase) * gait.amplitude
  let scale = player.entity_height / 32.0
  // Lean from the hips, keeping the neck on the eye ray's vertical axis.
  let crouching = player.is_crouching()
  let lean = if crouching {
    0.4
  } else if swim is Some(stroke) {
    stroke.weight * (0.19 * stroke.forward - 0.12 * stroke.rise)
  } else {
    0.0
  }
  let hip_z = -12.0 * @math.sin(lean)
  let neck = 12.0 * @math.cos(lean)
  let hip = if seated {
    player.seated_hip_height() / scale
  } else if crouching {
    crouched_head_height(player) / scale - 4.0 - neck
  } else if swim is Some(_) {
    // Move the hips, not the head, as the swimmer leans into the stroke.
    24.0 - neck
  } else {
    // The supporting foot is the lower edge of a rotated box, not the
    // projection of its centre. Keep that edge on the collision floor.
    12.0 * @math.cos(swing) + 2.0 * @math.sin(swing).abs()
  }
  // Skin front is +Z. The head cancels the torso's lateral turn so its
  // forward axis remains the same as the player's +X-based aim ray.
  let charge = player.bow_charge()
  let body_turn = if charge is Some(_) { 0.0 } else { gait.turn }
  let yaw = @math.PI * 0.5 - player.yaw() - body_turn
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
  fn draw_equipment(item : HeldMesh, model : @ffi.Float32Array) -> Unit {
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
    draw_equipment(
      hand.item_mesh(lantern.stack.target),
      @camera.mat4_mul(mount, torso.model, mount),
    )
  }
  let target = game.displayed_item()
  let left = if charge is Some(t) {
    // Aim the other arm from the left shoulder at the nock, not the grip.
    let reach = BOW_REACH - bow_draw_length(t)
    let up = @math.sin(player.pitch())
    let forward = @math.cos(player.pitch())
    let x = -12.0 + BOW_INSET + BOW_REST_X
    let y = BOW_HEIGHT * forward + reach * up
    let z = reach * forward - BOW_HEIGHT * up
    ArmPose::{
      pitch: -@math.PI * 0.5 - @math.atan2(y, (x * x + z * z).sqrt()),
      turn: @math.atan2(x, z),
    }
  } else {
    swim.map_or(ArmPose::{ pitch: -0.8 * swing, turn: 0.0 }, stroke => {
      stroke.paddle(1.0)
    })
  }
  let right = swim.map_or(ArmPose::{ pitch: 0.8 * swing, turn: 0.0 }, stroke => {
    stroke.paddle(-1.0)
  })
  let rest = if target is Some(_) {
    ArmPose::{ pitch: 0.5 * right.pitch - 0.3, turn: 0.5 * right.turn }
  } else {
    right
  }
  let guarding = player.is_guarding()
  let { pitch, turn } = if charge is Some(_) {
    ArmPose::{ pitch: -@math.PI * 0.5 - player.pitch(), turn: 0.0 }
  } else if guarding {
    ArmPose::{ pitch: -1.42, turn: 0.46 }
  } else {
    third_person_arm(game.hand_action, rest, player.pitch())
  }
  let shoulder_y = 10.0 * @math.cos(lean)
  let shoulder_z = -2.0 * @math.sin(lean)
  let arm = part(mesh.right_arm, -6.0, shoulder_y, shoulder_z, pitch, turn)
  if target is Some(bow) && bow.is_shortbow() {
    let grip = if charge is Some(_) {
      item_mount([BOW_INSET, -BOW_REACH, BOW_HEIGHT], 0.0, @math.PI * 0.5, 16.0)
    } else {
      item_mount([-1.8, -7.0, 2.0], 1.0, 0.0, 16.0)
    }
    draw_shortbow(@camera.mat4_mul(grip, arm.model, grip), charge, draw_equipment)
  } else if target is Some(target) {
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
    draw_equipment(item, @camera.mat4_mul(grip, arm.model, grip))
  }
  let parts = [
    torso,
    part(mesh.head, 0.0, neck + 4.0, 0.0, -player.pitch(), body_turn),
    part(mesh.left_arm, 6.0, shoulder_y, shoulder_z, left.pitch, left.turn),
    arm,
  ]
  fn add_leg(leg : PlayerLeg, x : Double, stride : Double, lift : Double) -> Unit {
    if swim is Some(stroke) && !crouching {
      let thigh = -0.38 * stroke.weight + stride
      let shin = 0.54 * stroke.weight + stride + lift
      let knee_y = -6.0 * @math.cos(thigh)
      let knee_z = hip_z - 6.0 * @math.sin(thigh)
      parts.push(part(leg.thigh, x, 0.0, hip_z, thigh, 0.0))
      parts.push(part(leg.shin, x, knee_y, knee_z, shin, 0.0))
      return
    }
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
