///|
fn model_yaw(kind : @entity.EntityKind, yaw : Double) -> Double {
  // Local -Z becomes +Z after the renderer's half turn. Navigation
  // measures yaw from +X towards +Z.
  match kind {
    Mob(Snowman) | Mob(Rabbit) | Mob(Moonbit) | Mob(Woodhen) | Mob(Rockshell) =>
      @math.PI / 2.0 - yaw
    _ => yaw
  }
}

///|
fn mob_rotation(yaw : Double, upside_down : Bool) -> Array[Double] {
  let rotation = [0.0, 0.0, 0.0, 1.0]
  let pitch = if upside_down { @math.PI } else { 0.0 }
  ignore(@camera.quat_from_yaw_pitch(rotation, yaw, pitch))
  rotation
}

///|
/// The same column can retire and repopulate in one tick. Remove the old
/// generation's instances and pending loads before adding its replacements.
fn MobRuntime::apply_render_changes(
  self : MobRuntime,
  renderer : @gltf.GltfRenderer,
) -> Unit {
  if !self.pending_despawns.is_empty() {
    renderer.remove_entities(self.pending_despawns)
    self.pending_despawns.clear()
  }
  if !self.pending_spawns.is_empty() {
    for config in self.pending_spawns.values() {
      renderer.add_entity(config)
    }
    self.pending_spawns.clear()
  }
}

///|
fn MobFrame::apply(self : MobFrame, renderer : @gltf.GltfRenderer) -> Unit {
  // A movement transition in this same frame takes precedence over a preview.
  for (id, request) in self.requests {
    ignore(renderer.request_animation(id, request))
  }
  for (id, animation) in self.animations {
    ignore(@gltf.gltf_set_animation(renderer, id, animation))
  }
  for snapshot in self.snapshots {
    ignore(
      @gltf.gltf_set_position(
        renderer,
        snapshot.id,
        snapshot.position.x,
        snapshot.position.y + snapshot.render_y_offset,
        snapshot.position.z,
      ),
    )
    let yaw = model_yaw(snapshot.kind, snapshot.yaw)
    if snapshot.upside_down {
      let rotation = mob_rotation(yaw, true)
      ignore(
        @gltf.gltf_set_rotation(
          renderer,
          snapshot.id,
          rotation[0],
          rotation[1],
          rotation[2],
          rotation[3],
        ),
      )
    } else {
      ignore(@gltf.gltf_set_yaw(renderer, snapshot.id, yaw))
    }
  }
}
