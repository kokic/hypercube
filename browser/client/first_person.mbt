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
) -> HeldMesh {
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
    inventory.game_mode != "spectator" &&
    !player.vitals().dead else {
    return None
  }
  let target = inventory.held_item()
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
        model: first_person_arm_model,
        texture,
      }
      return Some(() => draw_arm(arm, projection, light))
    }
    Some(target) => {
      let held = self.item_mesh(target)
      (held, held.model.first_person_transform())
    }
  }
  let mvp = @camera.mat4_mul(projection, projection, model)
  Some(() => draw_item(held, mvp, light))
}
