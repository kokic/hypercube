///|
/// Create the glTF entity renderer using an initialized WebGPU render context.
pub fn create_gltf_renderer(
  gpu : @webgpu.RenderContext,
  configs : Array[GltfEntityConfig],
  sample_light? : (Double, Double, Double) -> Float,
) -> GltfRenderer {
  let renderer = GltfRenderer::{
    gpu,
    sample_light,
    white_texture: create_white_texture(gpu),
    assets: @hashmap.HashMap([]),
    textures: @hashmap.HashMap([]),
    instances: [],
  }
  for config in configs {
    renderer.add_entity(config)
  }
  renderer
}

///|
pub fn update_gltf_renderer(
  renderer : GltfRenderer,
  delta_seconds : Double,
  paused~ : (String) -> Bool,
  adjust_pose? : (String, String?, @ffi.Float32Array, GltfPose) -> Unit,
  on_pose? : (
    String,
    String,
    Float,
    Float,
    @ffi.Float32Array,
    Array[@ffi.Float32Array],
  ) -> Unit,
) -> Unit {
  for instance in renderer.instances {
    if paused(instance.id) {
      continue
    }
    let index = instance.animation_index
    let previous = instance.animation_time
    instance.update(delta_seconds, adjust_pose~)
    // A one-shot can switch clips inside update. Its two clocks are unrelated.
    guard on_pose is Some(notify) &&
      index == instance.animation_index &&
      instance.animation_speed > 0.0F &&
      previous != instance.animation_time &&
      instance.asset.animations.get(index) is Some(clip) else {
      continue
    }
    notify(
      instance.id,
      clip.name,
      previous,
      instance.animation_time,
      instance.model,
      instance.node_world,
    )
  }
}

///|
/// Draw opaque entities now. When supplied, `submit_blend` receives primitives
/// in traversal order for the world to sort together with water and blocks.
pub fn render_gltf_renderer(
  renderer : GltfRenderer,
  view : @ffi.Float32Array,
  view_projection : @ffi.Float32Array,
  camera_position : Array[Double],
  fog_color : Array[Double],
  fog_near : Double,
  fog_far : Double,
  cutouts~ : Array[CutoutPrimitive],
  submit_blend? : (Double, () -> Unit) -> Unit,
) -> Unit {
  guard !renderer.instances.is_empty() || !cutouts.is_empty() else { return }
  let (solid_entries, blend) = renderer.collect_draw_entries(
    camera_position, cutouts,
  )
  renderer.draw_entries(
    solid_entries, false, view, view_projection, fog_color, fog_near, fog_far,
  )
  if submit_blend is Some(submit) {
    for entry in blend {
      submit(entry.distance_squared.to_double(), () => {
        renderer.draw_entries(
          [entry],
          true,
          view,
          view_projection,
          fog_color,
          fog_near,
          fog_far,
        )
      })
    }
  } else {
    sort_gltf_blend_entries(blend)
    renderer.draw_entries(
      blend, true, view, view_projection, fog_color, fog_near, fog_far,
    )
  }
}
