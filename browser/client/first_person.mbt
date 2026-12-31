///|
pub struct HeldMesh {
  priv model : ItemModelKind
  mesh : @mesh.MeshData
  shader : String
  blend : Bool
}

///|
priv struct FirstPersonRenderer {
  sprites : Map[String, HeldMesh]
  blocks : Map[String, HeldMesh]
  mut equipped : (@item.Category, @schema.UniqueID)?
  mut lower : Double
}

///|
fn FirstPersonRenderer::new() -> FirstPersonRenderer {
  { sprites: Map([]), blocks: Map([]), equipped: None, lower: 0.0 }
}

///|
fn FirstPersonRenderer::block(
  self : FirstPersonRenderer,
  name : String,
) -> HeldMesh {
  if self.blocks.get(name) is Some(held) {
    return held
  }
  let definition = @block.lookup_by_name(name).unwrap()
  if definition.item_sprite() is Some(texture) {
    return self.sprites[texture]
  }
  let block = @block.render_registry.get_by_name(name).unwrap()
  let (shader, blend) = match block.block.render_pass {
    @engine.RenderPass::Opaque => ("world", false)
    @engine.RenderPass::Tinted => ("leaf", false)
    @engine.RenderPass::Translucent => ("world", true)
    @engine.RenderPass::Liquid => ("water", true)
  }
  let held = HeldMesh::{
    model: if definition.facing is Horizontal || name == "pumpkin" {
      Orientable
    } else {
      BlockModel
    },
    mesh: build_item_block(definition, block),
    shader,
    blend,
  }
  self.blocks[name] = held
  held
}

///|
fn FirstPersonRenderer::item_mesh(
  self : FirstPersonRenderer,
  target : @item.UseTarget,
  held_by? : GameRuntime,
) -> HeldMesh {
  if held_by is Some(game) {
    if target.is_camp_compass() {
      return self.sprites[game.compass_texture()]
    }
    if game.fishing is Some(_) && target.is_fishing_rod() {
      return self.sprites[@item.CAST_ROD_TEXTURE]
    }
  }
  match target {
    KnownBlock(name) => self.block(name)
    KnownItem(item) => self.sprites[item.texture]
  }
}

///|
fn FirstPersonRenderer::projection(
  self : FirstPersonRenderer,
  aspect : Double,
  gait : PlayerGait,
) -> @ffi.Float32Array {
  // Fit the same 70° hand camera into the lower right of any viewport.
  // Scaling both pixel axes together preserves perspective even in portrait.
  let frame_aspect = 16.0 / 9.0
  let projection = @camera.mat4_perspective(
    @camera.mat4_create(), @math.PI * 70.0 / 180.0, frame_aspect, 0.05, 3.0,
  )
  let m = projection.values()
  let width = (frame_aspect / aspect).min(1.0)
  let height = (aspect / frame_aspect).min(1.0)
  m[0] = m[0] * width
  m[5] = m[5] * height
  m[8] = width - 1.0
  m[9] = 1.0 - height
  // P * T: gait and equipping move the whole grip in camera space,
  // not the vanishing point or the orientation of individual models.
  let sway = 0.04 * gait.amplitude * @math.sin(gait.phase)
  let bob = 0.0225 * gait.amplitude * @math.cos(2.0 * gait.phase)
  m[12] = m[0] * sway
  m[13] = m[5] * (bob - 0.65 * self.lower * self.lower)
  projection
}

///|
let first_person_arm_model : @ffi.Float32Array = {
  // The skin faces +Z, with the inside of its right arm on +X. Turn the
  // player towards -Z before lifting the fist 30° above horizontal.
  let raised = @camera.quat_from_yaw_pitch(
    [0.0, 0.0, 0.0, 1.0], @math.PI, -2.0 * @math.PI / 3.0,
  )
  // Roll around the arm's own axis, not the camera's viewing axis.
  let wrist = @camera.quat_from_yaw_pitch(
    [0.0, 0.0, 0.0, 1.0], -@math.PI / 12.0, 0.0,
  )
  let pixel = 1.0 / 16.0
  @camera.mat4_from_trs(
    @camera.mat4_create(),
    [10.0 * pixel, -10.0 * pixel, -6.0 * pixel],
    @camera.quat_mul(raised, raised, wrist),
    [pixel, pixel, pixel],
  )
}

///|
let lowered_shield : @ffi.Float32Array = right_hand_display(
  -52.0, -8.0, (2.0, -0.5, 0.0), 0.72,
)

///|
let raised_shield : @ffi.Float32Array = right_hand_display(
  -12.0, 0.0, (-2.0, 2.0, 1.0), 0.78,
)

///|
let lowered_shortbow : @ffi.Float32Array = right_hand_display(
  211.0, -17.0, (0.5, 2.4, -1.6), 0.9,
)

///|
fn GameRuntime::first_person_pose(
  self : GameRuntime,
  model : @ffi.Float32Array,
) -> @ffi.Float32Array {
  guard self.hand_action is Some(action) else { return model }
  let reach = action.reach()
  let sweep = @math.sin(2.0 * @math.PI * action.progress)
  let (x, y, z, yaw, pitch) = match (action.held, action.kind) {
    (None, _) =>
      (-0.04 * reach, 0.0, -0.05 * reach, 0.53 * reach, 0.12 * sweep)
    (_, Strike) =>
      (-0.29 * reach, 0.10 * reach + 0.11 * sweep, -0.18 * reach,
       0.52 * reach, -0.36 * reach + 0.25 * sweep)
    (_, Tool) =>
      (-0.23 * reach, 0.06 * reach + 0.12 * sweep, -0.18 * reach,
       0.56 * reach, -0.68 * reach)
    (_, Place) =>
      (-0.16 * reach, 0.09 * reach, -0.22 * reach, 0.16 * reach, -0.14 * reach)
    (_, Bucket) =>
      (-0.21 * reach, 0.07 * reach - 0.07 * sweep, -0.12 * reach,
       0.46 * reach, -0.58 * reach)
    (_, Eat) =>
      (-0.51 * reach, (0.04 + 0.035 * action.bite()) * reach, 0.04 * reach,
       1.15 * reach, -0.18 * reach)
  }
  // Rotate about the model's own grip (the shoulder for an empty hand),
  // then displace that grip in camera space. Never mutate the cached pose.
  let pose = @camera.mat4_from_trs(
    @camera.mat4_create(),
    [0.0, 0.0, 0.0],
    @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], yaw, pitch),
    [1.0, 1.0, 1.0],
  )
  let m = @camera.mat4_mul(pose, pose, model).values()
  let base = model.values()
  m[12] = base[12] + x
  m[13] = base[13] + y
  m[14] = base[14] + z
  pose
}

///|
fn FirstPersonRenderer::frame(
  self : FirstPersonRenderer,
  game : GameRuntime,
  scene : SceneRenderer,
  delta : Double,
  aspect : Double,
  draw_arm : (@gltf.CutoutPrimitive, @ffi.Float32Array, Float) -> Unit,
  draw_item : (HeldMesh, @ffi.Float32Array, Float) -> Unit,
) -> (() -> Unit)? {
  let player = game.player_runtime
  let inventory = player.inventory_snapshot()
  guard game.perspective is FirstPerson &&
    !player.is_boating() &&
    inventory.game_mode != "spectator" &&
    !player.vitals().dead else {
    return None
  }
  let target = game.displayed_item()
  let key = target.map(item => (item.category(), item.name()))
  if self.equipped != key {
    self.equipped = key
    self.lower = 1.0
  }
  self.lower = (self.lower - delta * 5.0).max(0.0)
  let eye = game.player_eye()
  let light = scene.entities.sample_light.map_or(1.0F, sample => {
    sample(eye[0], eye[1], eye[2])
  })
  let projection = self.projection(aspect, game.gait)
  let (held, model) = match target {
    None => {
      guard scene.skin is Some(texture) else { return None }
      let arm = @gltf.CutoutPrimitive::{
        primitive: scene.mesh.right_arm,
        model: game.first_person_pose(first_person_arm_model),
        texture,
      }
      return Some(() => draw_arm(arm, projection, light))
    }
    Some(target) if target.is_shortbow() => {
      let charge = player.bow_charge()
      let bow = match charge {
        None => game.first_person_pose(lowered_shortbow)
        Some(t) =>
          right_hand_display(
            205.0 - 10.0 * t,
            -11.0 + 8.0 * t,
            (-2.8 - 1.9 * t, 3.8 + 0.9 * t, -1.0 + 1.5 * t),
            0.94,
          )
      }
      let mvp = @camera.mat4_mul(projection, projection, bow)
      return Some(() => {
        draw_shortbow(mvp, charge, (item, matrix) => draw_item(item, matrix, light))
      })
    }
    Some(target) => {
      let held = self.item_mesh(target, held_by=game)
      let display = if target.is_camp_compass() || target.is_field_map() {
        face_on_display
      } else if target.is_fishing_rod() {
        rod_display
      } else if target.is_shield() {
        if player.is_guarding() { raised_shield } else { lowered_shield }
      } else if target is KnownItem(item) &&
        item.name is (@item.IRON_SWORD | @item.ARROW) {
        sword_display
      } else {
        held.model.first_person_transform()
      }
      (held, game.first_person_pose(display))
    }
  }
  let mvp = @camera.mat4_mul(projection, projection, model)
  Some(() => draw_item(held, mvp, light))
}
