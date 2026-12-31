///|
fn MobSpec::render_config(
  self : MobSpec,
  id : String,
  kind : @entity.MobKind,
  position : @entity.EntityPosition,
  render_y_offset : Double,
  yaw : Double,
  upside_down : Bool,
  scale : Array[Double],
  animation : String,
) -> @gltf.GltfEntityConfig {
  @gltf.entity_config(
    id,
    self.model_url,
    motion_url=self.motion_url,
    blend_seconds=if self.motion_url is Some(_) { 0.14 } else { 0.0 },
    one_shot=self.arrival_animation.map(name => (name, self.idle_animation)),
    texture=self.texture_url,
    position=[position.x, position.y + render_y_offset, position.z],
    rotation=mob_rotation(model_yaw(Mob(kind), yaw), upside_down),
    scale~,
    animation~,
  )
}

///|
fn navigation_height(kind : @entity.MobKind, scale_y : Double) -> Int32 {
  // Include the ear tips at the apex, not just the standing pose.
  match kind {
    Moonbit => (2.08 * scale_y.abs()).ceil().to_int().max(1)
    Rabbit => (1.21 * scale_y.abs()).ceil().to_int().max(1)
    Woodhen | Rockshell => scale_y.abs().ceil().to_int().max(1)
    Snowman => 3
    Zombie => 2
  }
}

///|
pub fn MobRuntime::spawn(self : MobRuntime, request : MobSpawnRequest) -> Bool {
  let spec = mob_spec(request.kind)
  let spawn = @entity.EntitySpawn::new(
    request.id,
    Mob(request.kind),
    request.x,
    request.y,
    request.z,
    spec.render_y_offset,
    spec.move_speed,
    spec.turn_speed,
    upside_down=request.upside_down,
    yaw=request.yaw,
  )
  guard self.entity_runtime.spawn(spawn) else { false }
  if !spawn.kind.is_wild() {
    self.commandable[spawn.id] = spec.orders(request.kind, request.scale[1])
  }
  let config = spec.render_config(
    spawn.id,
    request.kind,
    spawn.position,
    spawn.render_y_offset,
    spawn.yaw,
    spawn.upside_down,
    request.scale,
    request.animation,
  )
  self.pending_spawns[spawn.id] = config
  true
}

///|
pub fn MobRuntime::restore_entities(
  self : MobRuntime,
  saved_entities : Array[@entity.EntitySave],
) -> Unit {
  self.reset()
  self.entity_runtime.restore_entities(
    saved_entities.map(entity => {
      guard entity.kind is Mob(kind) && kind != Zombie else { return entity }
      let spec = mob_spec(kind)
      entity.with_movement_speeds(spec.move_speed, spec.turn_speed)
    }),
  )
  let riding = self.bind_demo_ride()
  for entity in self.entity_runtime.snapshots() {
    guard entity.kind is Mob(kind) else { continue }
    let spec = mob_spec(kind)
    let scale = spec.default_scale(entity.id)
    let is_rider = riding && entity.id == DEMO_RIDER_ID
    if !is_rider {
      self.commandable[entity.id] = spec.orders(kind, scale[1])
    }
    let animation = if is_rider {
      RIDING_ANIMATION
    } else if self.entity_runtime.is_moving(entity.id) {
      spec.walk_animation
    } else {
      spec.idle_animation
    }
    let config = spec.render_config(
      entity.id,
      kind,
      entity.position,
      entity.render_y_offset,
      entity.yaw,
      entity.upside_down,
      scale,
      animation,
    )
    self.pending_spawns[entity.id] = config
  }
}
