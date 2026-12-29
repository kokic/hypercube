///|
pub struct HeldMesh {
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
  let block = @block.render_registry.get_by_name(name).unwrap()
  let (shader, blend) = match block.block.render_pass {
    @engine.RenderPass::Opaque => ("world", false)
    @engine.RenderPass::Tinted => ("leaf", false)
    @engine.RenderPass::Translucent => ("world", true)
    @engine.RenderPass::Liquid => ("water", true)
  }
  let held = HeldMesh::{
    mesh: @ui.build_ui_item_mesh(@block.render_registry, block.internal_id),
    shader,
    blend,
  }
  self.blocks[name] = held
  held
}

///|
fn FirstPersonRenderer::projection(
  self : FirstPersonRenderer,
  aspect : Double,
  gait : PlayerGait,
) -> @ffi.Float32Array {
  // Off-axis frustum: anchor the grip near the lower right, scaling with
  // the shorter side so a narrow viewport never pushes it over the aim ray.
  let projection = @camera.mat4_perspective(
    @camera.mat4_create(), @math.PI * 0.5, aspect, 0.1, 3.0,
  )
  let m = projection.values()
  let height = aspect.min(1.0)
  let width = height / aspect
  m[0] = width
  m[5] = height
  m[8] = -1.0 + (0.76 + 0.08 * gait.amplitude * @math.sin(gait.phase)) * width
  let bob = 0.045 * gait.amplitude * @math.cos(2.0 * gait.phase)
  m[9] = 1.0 - (0.46 + bob - 0.65 * self.lower * self.lower) * height
  projection
}

///|
fn grip_transform(
  scale : Double,
  yaw : Double,
  pitch : Double,
  roll : Double,
) -> @ffi.Float32Array {
  let rotation = @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], yaw, pitch)
  let half = roll * 0.5
  ignore(
    @camera.quat_mul(rotation, rotation, [
      0.0, 0.0, @math.sin(half), @math.cos(half),
    ]),
  )
  @camera.mat4_from_trs(
    @camera.mat4_create(),
    [0.0, 0.0, -1.0],
    rotation,
    [scale, scale, scale],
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
  let gait = game.gait
  let projection = self.projection(aspect, gait)
  let sway = 0.12 * gait.amplitude * @math.sin(gait.phase)
  let (held, model) = match target {
    None => {
      guard scene.skin is Some(texture) else { return None }
      let primitive = scene.mesh.right_arm
      let model = grip_transform(0.069, 0.48 + sway, 2.32, 0.0)
      // The mesh pivots at the shoulder; anchor the wrist instead.
      let m = model.values()
      for axis in 0..<3 {
        m[12 + axis] += 8.0 * m[4 + axis]
      }
      let arm = @gltf.CutoutPrimitive::{ primitive, model, texture }
      return Some(() => draw_arm(arm, projection, light))
    }
    Some(KnownBlock(name)) =>
      (self.block(name), grip_transform(0.46, -0.65 + sway, 0.34, 0.0))
    Some(KnownItem(item)) => {
      let model = match item.grip {
        DiagonalTool => grip_transform(0.75, -0.48 + sway, -0.12, 1.06)
        Upright => grip_transform(0.62, -0.56 + sway, -0.1, 0.12)
      }
      (self.sprites[item.texture], model)
    }
  }
  let mvp = @camera.mat4_mul(projection, projection, model)
  Some(() => draw_item(held, mvp, light))
}
