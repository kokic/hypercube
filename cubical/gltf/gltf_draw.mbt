///|
/// Rigid, non-mirrored meshes supplied by the caller for this frame only.
/// They share the opaque pass without entering the scene's entity registry.
pub(all) struct CutoutPrimitive {
  primitive : GltfPrimitiveInstance
  model : @ffi.Float32Array
  texture : @webgpu.Texture
}

///|
priv struct GltfDrawEntry {
  primitive : GltfPrimitiveInstance
  model : @ffi.Float32Array
  mirrored : Bool
  texture : @webgpu.Texture
  has_texture : Bool
  factor_r : Float
  factor_g : Float
  factor_b : Float
  factor_a : Float
  alpha_mask : Bool
  alpha_cutoff : Float
  double_sided : Bool
  distance_squared : Float
  light_scale : Float
}

///|
fn GltfInstance::material_for(
  self : GltfInstance,
  primitive : GltfPrimitiveInstance,
) -> (GltfMaterial, @webgpu.Texture, Bool) {
  let material = self.asset.materials
    .get(primitive.material_index)
    .unwrap_or(self.asset.materials[0])
  let selected_texture = if self.texture_by_index.get(primitive.material_index)
    is Some(texture) {
    Some(texture)
  } else if material.name is Some(name) &&
    self.texture_by_name.get(name) is Some(texture) {
    Some(texture)
  } else {
    self.default_texture
  }
  selected_texture.map_or((material, material.texture, material.has_texture), texture => {
    (material, texture, true)
  })
}

///|
fn sort_gltf_blend_entries(entries : Array[GltfDrawEntry]) -> Unit {
  for index in 1..<entries.length() {
    let entry = entries[index]
    let mut destination = index
    while destination > 0 &&
          entry.distance_squared > entries[destination - 1].distance_squared {
      entries[destination] = entries[destination - 1]
      destination -= 1
    }
    entries[destination] = entry
  }
}

///|
fn GltfRenderer::collect_draw_entries(
  self : GltfRenderer,
  camera_position : Array[Double],
  cutouts : Array[CutoutPrimitive],
) -> (Array[GltfDrawEntry], Array[GltfDrawEntry]) {
  let solid_entries : Array[GltfDrawEntry] = []
  let blend : Array[GltfDrawEntry] = []
  let world_center = [0.0, 0.0, 0.0]
  fn sample_center(
    primitive : GltfPrimitiveInstance,
    model : @ffi.Float32Array,
  ) -> (Float, Float) {
    ignore(
      @camera.transform_point(world_center, model, [
        primitive.center_x.to_double(),
        primitive.center_y.to_double(),
        primitive.center_z.to_double(),
      ]),
    )
    let light = self.sample_light.map_or(1.0F, sample => {
      sample(world_center[0], world_center[1], world_center[2])
    })
    let dx = Float::from_double(world_center[0] - camera_position[0])
    let dy = Float::from_double(world_center[1] - camera_position[1])
    let dz = Float::from_double(world_center[2] - camera_position[2])
    (light, dx * dx + dy * dy + dz * dz)
  }
  for part in cutouts {
    let (light_scale, distance_squared) = sample_center(part.primitive, part.model)
    solid_entries.push({
      primitive: part.primitive,
      model: part.model,
      mirrored: false,
      texture: part.texture,
      has_texture: true,
      factor_r: 1.0F,
      factor_g: 1.0F,
      factor_b: 1.0F,
      factor_a: 1.0F,
      alpha_mask: true,
      alpha_cutoff: 0.5F,
      double_sided: false,
      distance_squared,
      light_scale,
    })
  }
  for instance in self.instances {
    for node_index, node in instance.asset.nodes {
      guard node.mesh >= 0 else { continue }
      guard instance.asset.meshes.get(node.mesh) is Some(mesh) else { continue }
      let model = @camera.mat4_create()
      ignore(
        @camera.mat4_mul(model, instance.model, instance.node_world[node_index]),
      )
      let m = model.values()
      let determinant = m[0] * (m[5] * m[10] - m[9] * m[6]) -
        m[4] * (m[1] * m[10] - m[9] * m[2]) +
        m[8] * (m[1] * m[6] - m[5] * m[2])
      // Zero scale hides the mesh and has no invertible normal transform.
      guard determinant != 0.0 else { continue }
      for primitive in mesh.primitives {
        let (material, texture, has_texture) = instance.material_for(primitive)
        let (light_scale, distance_squared) = sample_center(primitive, model)
        let entry = GltfDrawEntry::{
          primitive,
          model,
          mirrored: determinant < 0.0,
          texture,
          has_texture,
          factor_r: material.factor_r,
          factor_g: material.factor_g,
          factor_b: material.factor_b,
          factor_a: material.factor_a,
          alpha_mask: material.alpha_mode == "MASK",
          alpha_cutoff: material.alpha_cutoff,
          double_sided: material.double_sided,
          distance_squared,
          light_scale,
        }
        if material.alpha_mode == "BLEND" {
          blend.push(entry)
        } else {
          solid_entries.push(entry)
        }
      }
    }
  }
  sort_gltf_blend_entries(blend)
  (solid_entries, blend)
}

///|
fn GltfRenderer::draw_entries(
  self : GltfRenderer,
  entries : Array[GltfDrawEntry],
  blend : Bool,
  view : @ffi.Float32Array,
  view_projection : @ffi.Float32Array,
  fog_color : Array[Double],
  fog_near : Double,
  fog_far : Double,
) -> Unit {
  for entry in entries {
    draw_gpu_primitive(
      self.gpu,
      entry.primitive.mesh,
      entry.model,
      view,
      view_projection,
      [fog_color[0], fog_color[1], fog_color[2]],
      fog_near,
      fog_far,
      entry.texture,
      entry.has_texture,
      [entry.factor_r, entry.factor_g, entry.factor_b, entry.factor_a],
      entry.alpha_mask,
      entry.alpha_cutoff,
      entry.light_scale,
      blend,
      entry.mirrored,
      entry.double_sided,
    )
  }
}

///|
extern "js" fn draw_gpu_primitive(
  gpu : @webgpu.RenderContext,
  mesh : @webgpu.Mesh,
  model : @ffi.Float32Array,
  view : @ffi.Float32Array,
  mvp : @ffi.Float32Array,
  fog : FixedArray[Double],
  near : Double,
  far : Double,
  texture : @webgpu.Texture,
  has_texture : Bool,
  color : FixedArray[Float],
  mask : Bool,
  cutoff : Float,
  light : Float,
  blend : Bool,
  mirrored : Bool,
  double_sided : Bool,
) -> Unit =
  #| (gpu, ...args) => gpu.drawGltf(...args)
