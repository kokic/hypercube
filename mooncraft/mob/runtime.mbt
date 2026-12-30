///|
/// CPU output of one mob update. Rendering consumes this after simulation.
priv struct MobFrame {
  changes : Array[RenderChange]
  snapshots : Array[@entity.EntitySnapshot]
  requests : Array[(String, @gltf.AnimationRequest)]
  animations : Array[(String, String)]
}

///|
pub fn MobRuntime::is_moving(self : MobRuntime, id : String) -> Bool {
  self.entity_runtime.is_moving(id)
}

///|
pub fn MobRuntime::stride_paused(self : MobRuntime, id : String) -> Bool {
  // A first order can take several frames to plan too, but its idle pose
  // or explicitly previewed clip should keep playing during that search.
  self.path_searches.contains(id) && self.is_moving(id)
}

///|
fn MobRuntime::advance(self : MobRuntime, delta : Double) -> MobFrame {
  let changes = self.pending_render.copy()
  self.pending_render.clear()
  let requests = self.animation_requests.iter().to_array()
  self.animation_requests.clear()
  let animations : Array[(String, String)] = []
  // AI drains navigation requests; let a new order interrupt the swing first.
  self.tick_zombie_attack(delta, animations)
  let events = self.tick_ai()
  // A replacement search is anchored at the current position. Keep the old
  // route paused there until the result, so a failed order can resume it.
  events.append(
    self.entity_runtime.tick(delta, paused=id => {
      self.path_searches.contains(id) ||
      self.rockshells.residents.get(id) is Some({ action: Staggered(_, _), .. })
    }),
  )
  for event in events {
    let transition = match event {
      MovementStarted(id) => Some((id, true))
      MovementCompleted(id) | MovementCancelled(id) => Some((id, false))
      WaypointReached(_, _) => None
    }
    guard transition is Some((id, moving)) else { continue }
    guard self.entity_runtime.kind(id) is Some(Mob(kind)) else { continue }
    if kind is Zombie && event is MovementCompleted(ZOMBIE_0_ID) {
      self.zombie_attack_remaining = ZOMBIE_ATTACK_SECONDS
      animations.push((id, ZOMBIE_ATTACK_ANIMATION))
      continue
    }
    let spec = mob_spec(kind)
    let animation = if moving {
      spec.walk_animation
    } else if event is MovementCompleted(_) {
      spec.arrival_animation.unwrap_or(spec.idle_animation)
    } else {
      spec.idle_animation
    }
    animations.push((id, animation))
  }
  { changes, snapshots: self.entity_runtime.snapshots(), requests, animations, }
}

///|
pub fn MobRuntime::tick(
  self : MobRuntime,
  renderer : @gltf.GltfRenderer,
  terrain : @chunk.ChunkRuntime,
  player : @player.PlayerRuntime,
  delta : Double,
) -> Unit {
  if delta > 0.0 && terrain.world.world_type() is (Infinite | Finite) {
    let view = WildlifeView::new(terrain, player)
    self.tick_woodhens(view, delta)
    self.survey_rockshells(view, player, renderer, delta)
  }
  self.advance(delta).apply(renderer)
  self.render_demo_ride(renderer)
}
