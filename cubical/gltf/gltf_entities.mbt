///|
pub fn GltfRenderer::load_texture(
  self : GltfRenderer,
  url : String,
  entity_id? : String,
  on_load : (@webgpu.Texture) -> Unit,
) -> Unit {
  let absolute_url = absolute_asset_url(url)
  match self.textures.get(absolute_url) {
    Some(ReadyTexture(texture)) => on_load(texture)
    Some(LoadingTexture(waiters)) => waiters.push({ entity_id, on_load, })
    Some(FailedTexture) => ()
    None => {
      self.textures[absolute_url] = LoadingTexture([{ entity_id, on_load, }])
      load_image_url(
        absolute_url,
        image => {
          guard !self.gpu.is_disposed() else { () }
          let texture = create_texture_from_image(
            self.gpu,
            image,
            9728,
            9728,
            33071,
            33071,
          )
          guard self.textures.get(absolute_url)
            is Some(LoadingTexture(waiters)) else {
            ()
          }
          self.textures[absolute_url] = ReadyTexture(texture)
          waiters.each(waiter => (waiter.on_load)(texture))
        },
        message => {
          self.textures[absolute_url] = FailedTexture
          log_gltf_error(message)
        },
      )
    }
  }
}

///|
fn GltfAsset::animation_index(self : GltfAsset, name : String) -> Int32? {
  if name == "none" {
    return Some(-1)
  }
  self.animations.search_by(clip => clip.name == name)
}

///|
fn GltfAsset::resolve_animation(
  self : GltfAsset,
  request : AnimationRequest,
  one_shot : (String, String)?,
) -> (Int32, Int32?)? {
  let (name, next) = match (request, one_shot) {
    (Once(name, next), _) => (name, next)
    (Named(name), Some((once, next))) if name == once => (name, next)
    (Named(name), _) => return self.animation_index(name).map(index => (index, None))
  }
  guard self.animation_index(name) is Some(index) && index >= 0 &&
    self.animation_index(next) is Some(return_to) else { return None }
  Some((index, Some(return_to)))
}

///|
fn PendingGltfEntity::new(config : GltfEntityConfig) -> PendingGltfEntity {
  { config, requests: [Named(config.animation)] }
}

///|
fn PendingGltfEntity::request_animation(
  self : PendingGltfEntity,
  request : AnimationRequest,
) -> Unit {
  // Until the clips arrive, only the last occurrence of each request can win.
  if self.requests.last() == Some(request) {
    return
  }
  if self.requests.search(request) is Some(index) {
    ignore(self.requests.remove(index))
  }
  self.requests.push(request)
}

///|
fn PendingGltfEntity::initial_animation(
  self : PendingGltfEntity,
  asset : GltfAsset,
) -> (Int32, Int32?) {
  for request in self.requests.rev_iter() {
    if asset.resolve_animation(request, self.config.one_shot) is Some(playback) {
      return playback
    }
  }
  (-1, None)
}

///|
fn GltfInstance::new(
  entity : PendingGltfEntity,
  asset : GltfAsset,
) -> GltfInstance {
  let config = entity.config
  let (animation_index, return_to) = entity.initial_animation(asset)
  let rotation = [0.0, 0.0, 0.0, 1.0]
  ignore(@camera.quat_normalize(rotation, config.rotation))
  ignore(@camera.quat_apply_yaw_offset(rotation, rotation, @math.PI))
  let model = @camera.mat4_create()
  ignore(@camera.mat4_from_trs(model, config.position, rotation, config.scale))
  let instance = GltfInstance::{
    id: config.id,
    asset,
    model,
    model_position: config.position.copy(),
    model_rotation: rotation.copy(),
    model_scale: config.scale.copy(),
    base_model_rotation: rotation.copy(),
    node_local: asset.nodes.map(_ => @camera.mat4_create()),
    node_world: asset.nodes.map(_ => @camera.mat4_create()),
    animation_index,
    return_to,
    animation_time: 0.0F,
    animation_speed: Float::from_double(config.speed),
    animation_looped: config.looped,
    one_shot: config.one_shot,
    blend: if config.blend_seconds > 0.0 {
      Some({ duration: config.blend_seconds, current: None, transition: None, })
    } else {
      None
    },
    default_texture: None,
    texture_by_index: @hashmap.HashMap([]),
    texture_by_name: @hashmap.HashMap([]),
  }
  instance.update(0.0)
  instance
}

///|
fn GltfRenderer::create_instance(
  self : GltfRenderer,
  entity : PendingGltfEntity,
  asset : GltfAsset,
) -> Unit {
  let config = entity.config
  let instance = GltfInstance::new(entity, asset)
  self.instances.push(instance)
  if config.texture.length() > 0 {
    self.load_texture(config.texture, entity_id=instance.id, texture => {
      instance.default_texture = Some(texture)
    })
  }
  for texture_override in config.texture_overrides {
    self.load_texture(texture_override.texture, entity_id=instance.id, texture => {
      instance.texture_by_index[texture_override.index] = texture
    })
  }
  for material_override in config.material_texture_overrides {
    self.load_texture(material_override.texture, entity_id=instance.id, texture => {
      instance.texture_by_name[material_override.material] = texture
    })
  }
}

///|
/// Array::retain leaves old references in the unused tail. Reuse a live
/// reference there so the next spawn can still use the reserved capacity.
fn[T] retain_live_entries(entries : Array[T], keep : (T) -> Bool) -> Unit {
  let before = entries.length()
  entries.retain(keep)
  guard entries.length() < before else { return }
  match entries.last() {
    Some(live) => entries.release_unused(placeholder=live)
    None => entries.shrink_to_fit()
  }
}

///|
/// Asset loading can outlive an entity. Remove its queued config too, so a
/// completed fetch cannot reintroduce a resident of an unloaded column.
pub fn GltfRenderer::remove_entities(
  self : GltfRenderer,
  ids : Set[String],
) -> Unit {
  retain_live_entries(self.instances, instance => !ids.contains(instance.id))
  for slot in self.assets.values() {
    if slot is Loading(pending) {
      retain_live_entries(pending, entity => !ids.contains(entity.config.id))
    }
  }
  // Texture callbacks can hold a whole instance after its model is ready.
  for slot in self.textures.values() {
    if slot is LoadingTexture(waiters) {
      retain_live_entries(waiters, waiter => {
        match waiter.entity_id {
          Some(id) => !ids.contains(id)
          None => true
        }
      })
    }
  }
}

///|
fn GltfRenderer::find_instance(
  self : GltfRenderer,
  id : String,
) -> GltfInstance? {
  for instance in self.instances {
    if instance.id == id {
      return Some(instance)
    }
  }
  None
}

///|
fn GltfInstance::refresh_model(self : GltfInstance) -> Unit {
  ignore(@camera.quat_normalize(self.model_rotation, self.model_rotation))
  ignore(
    @camera.mat4_from_trs(
      self.model,
      self.model_position,
      self.model_rotation,
      self.model_scale,
    ),
  )
}

///|
/// Inherit the root heading, but let the child pose respond to the animated
/// node in parent model space, without inheriting the parent's scale.
pub fn GltfRenderer::align_to_node(
  self : GltfRenderer,
  id : String,
  parent_id : String,
  node : Int32,
  point : Array[Double],
  pivot_y~ : Double,
  pose_child~ : (@ffi.Float32Array, Array[@ffi.Float32Array]) -> Unit,
) -> Unit {
  guard self.find_instance(parent_id) is Some(parent) &&
    self.find_instance(id) is Some(child) &&
    parent.node_world.get(node) is Some(pose) else { return }
  let position = child.model_position
  ignore(@camera.transform_point(position, pose, point))
  ignore(@camera.transform_point(position, parent.model, position))
  position[1] -= pivot_y * child.model_scale[1]
  for i in 0..<4 {
    child.model_rotation[i] = parent.model_rotation[i]
  }
  child.refresh_model()
  pose_child(pose, child.node_local)
  child.update_world()
}

///|
pub fn gltf_set_animation(
  renderer : GltfRenderer,
  id : String,
  animation : String,
) -> Bool {
  renderer.request_animation(id, Named(animation))
}

///|
pub fn GltfRenderer::request_animation(
  self : GltfRenderer,
  id : String,
  request : AnimationRequest,
) -> Bool {
  if self.find_instance(id) is Some(instance) {
    guard instance.asset.resolve_animation(request, instance.one_shot)
      is Some((index, return_to)) else {
      return false
    }
    instance.play(index, return_to)
    return true
  }
  // Movement events fire once, even when the model is still loading.
  for slot in self.assets.values() {
    guard slot is Loading(pending) else { continue }
    for entity in pending {
      if entity.config.id == id {
        entity.request_animation(request)
        return true
      }
    }
  }
  false
}

///|
fn GltfInstance::play(
  self : GltfInstance,
  index : Int32,
  return_to : Int32?,
) -> Unit {
  if self.blend is Some(blend) && blend.current is Some(pose) {
    blend.transition = Some((pose, 0.0))
  }
  self.animation_index = index
  self.return_to = return_to
  self.animation_time = 0.0F
}

///|
pub fn gltf_set_texture(
  renderer : GltfRenderer,
  id : String,
  url : String,
) -> Bool {
  guard renderer.find_instance(id) is Some(instance) else { false }
  renderer.load_texture(url, entity_id=id, texture => {
    instance.default_texture = Some(texture)
  })
  true
}

///|
pub fn gltf_set_rotation(
  renderer : GltfRenderer,
  id : String,
  x : Double,
  y : Double,
  z : Double,
  w : Double,
) -> Bool {
  guard renderer.find_instance(id) is Some(instance) else { false }
  ignore(
    @camera.quat_apply_yaw_offset(
      instance.model_rotation,
      [x, y, z, w],
      @math.PI,
    ),
  )
  instance.refresh_model()
  true
}

///|
pub fn gltf_set_yaw(renderer : GltfRenderer, id : String, yaw : Double) -> Bool {
  guard renderer.find_instance(id) is Some(instance) else { false }
  ignore(
    @camera.quat_apply_yaw_offset(
      instance.model_rotation,
      [0.0, 0.0, 0.0, 1.0],
      yaw + @math.PI,
    ),
  )
  instance.refresh_model()
  true
}

///|
pub fn gltf_set_scale(
  renderer : GltfRenderer,
  id : String,
  x : Double,
  y : Double,
  z : Double,
) -> Bool {
  guard renderer.find_instance(id) is Some(instance) else { false }
  guard x != 0.0 && y != 0.0 && z != 0.0 else { false }
  instance.model_scale[0] = x
  instance.model_scale[1] = y
  instance.model_scale[2] = z
  instance.refresh_model()
  true
}

///|
fn gltf_look_at(
  renderer : GltfRenderer,
  id : String,
  x : Double,
  y : Double,
  z : Double,
  with_pitch : Bool,
) -> Bool {
  guard renderer.find_instance(id) is Some(instance) else { false }
  let dx = x - instance.model_position[0]
  let dy = y - instance.model_position[1]
  let dz = z - instance.model_position[2]
  let horizontal = (dx * dx + dz * dz).sqrt()
  guard horizontal > 0.000001 || (with_pitch && dy.abs() > 0.000001) else {
    false
  }
  let yaw = @math.atan2(dz, dx)
  let pitch = if with_pitch { @math.atan2(dy, horizontal) } else { 0.0 }
  let look = [0.0, 0.0, 0.0, 1.0]
  ignore(@camera.quat_from_yaw_pitch(look, yaw, pitch))
  ignore(
    @camera.quat_mul(
      instance.model_rotation,
      look,
      instance.base_model_rotation,
    ),
  )
  instance.refresh_model()
  true
}

///|
pub fn gltf_look_at_xz(
  renderer : GltfRenderer,
  id : String,
  x : Double,
  z : Double,
) -> Bool {
  gltf_look_at(renderer, id, x, 0.0, z, false)
}

///|
pub fn gltf_look_at_xyz(
  renderer : GltfRenderer,
  id : String,
  x : Double,
  y : Double,
  z : Double,
) -> Bool {
  gltf_look_at(renderer, id, x, y, z, true)
}

///|
pub fn gltf_entity_ids(renderer : GltfRenderer) -> Array[String] {
  renderer.instances.map(instance => instance.id)
}

///|
pub fn gltf_entity_count(renderer : GltfRenderer) -> Int32 {
  renderer.instances.length()
}

///|
pub fn gltf_get_position(
  renderer : GltfRenderer,
  id : String,
) -> Array[Double]? {
  renderer.find_instance(id).map(instance => instance.model_position.copy())
}

///|
pub fn gltf_set_position(
  renderer : GltfRenderer,
  id : String,
  x : Double,
  y : Double,
  z : Double,
) -> Bool {
  guard renderer.find_instance(id) is Some(instance) else { false }
  instance.model_position[0] = x
  instance.model_position[1] = y
  instance.model_position[2] = z
  instance.refresh_model()
  true
}
