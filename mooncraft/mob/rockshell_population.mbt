///|
priv struct RockshellHabitat {
  loading : Map[String, PathNode]
  residents : Map[String, RockshellBrain]
  mut survey_cell : Int32
  mut survey_delay : Double
}

///|
fn RockshellHabitat::new() -> RockshellHabitat {
  { loading: {}, residents: {}, survey_cell: 4, survey_delay: 0.6, }
}

///|
fn WildlifeView::rockshell_range(
  self : WildlifeView,
  home : PathNode,
  player : @player.PlayerRuntime,
) -> Bool {
  let pos = home.position()
  let distance = self.distance_squared(pos)
  guard distance >= 8.0 * 8.0 && distance <= 25.0 * 25.0 else { return false }
  fn clear(x : Double, y : Double, z : Double) -> Bool {
    let dx = x - pos.x
    let dy = y - pos.y
    let dz = z - pos.z
    dx * dx + dy * dy + dz * dz >= 10.0 * 10.0
  }
  let spawn = player.spawn_position
  clear(spawn[0], spawn[1], spawn[2]) &&
  player.camp_spawn().map_or(true, cot => {
    clear(cot.x.to_double() + 0.5, cot.y.to_double(), cot.z.to_double() + 0.5)
  })
}

///|
fn MobRuntime::survey_rockshells(
  self : MobRuntime,
  view : WildlifeView,
  player : @player.PlayerRuntime,
  renderer : @gltf.GltfRenderer,
  delta : Double,
) -> Unit {
  let habitat = self.rockshells
  if player.vitals().dead || player.inventory_snapshot().game_mode != "survival" {
    if !habitat.loading.is_empty() || !habitat.residents.is_empty() {
      for id in habitat.loading.keys() { self.retire_wild(id) }
      for id in habitat.residents.keys() { self.retire_wild(id) }
      self.rockshells = RockshellHabitat::new()
    }
    return
  }
  // Only drawn bodies participate in either side of combat. An asynchronous
  // fetch may finish after the player moved into the intended spawn pocket.
  habitat.loading.retain((id, home) => {
    if !view.rockshell_range(home, player) || !view.rockshell_shelter(home) ||
      !view.rockshell_clearance(home) {
      self.retire_wild(id)
      return false
    }
    guard @gltf.gltf_get_position(renderer, id) is Some(_) else { return true }
    habitat.residents[id] = RockshellBrain::new(home)
    false
  })
  habitat.survey_delay -= delta
  guard habitat.survey_delay <= 0.0 else { return }
  habitat.survey_delay = 0.3
  guard habitat.loading.length() + habitat.residents.length() < 3 else { return }
  let terrain = view.terrain
  let center = view.center
  let cell = if terrain.render_distance() == 0 { 4 } else { habitat.survey_cell }
  habitat.survey_cell = (cell + 1) % 9
  let cx = center.cx + cell % 3 - 1
  let cz = center.cz + cell / 3 - 1
  let id = "rockshell:\{cx},\{cz}"
  guard !habitat.residents.contains(id) && !habitat.loading.contains(id) else { return }
  let seed = wildlife_mix(
    terrain.world.seed() ^ (cx.reinterpret_as_uint() * 0x85ebca6bU) ^
    (cz.reinterpret_as_uint() * 0xc2b2ae35U),
  )
  guard view.rockshell_home(cx, cz, seed, player) is Some(home) else { return }
  let yaw = seed.to_double() / 4294967296.0 * 2.0 * @math.PI
  if self.spawn_wild(id, Rockshell, home, yaw) {
    habitat.loading[id] = home
  }
}

///|
/// Resolve contact after player motion, before the survival snapshot and HUD.
pub fn MobRuntime::tick_encounters(
  self : MobRuntime,
  terrain : @chunk.ChunkRuntime,
  player : @player.PlayerRuntime,
  delta : Double,
  emit : (EncounterEvent) -> Unit,
) -> Unit {
  guard delta > 0.0 && !self.rockshells.residents.is_empty() &&
    player.inventory_snapshot().game_mode == "survival" && !player.vitals().dead else { return }
  let view = WildlifeView::new(terrain, player)
  self.rockshells.residents.retain((id, brain) => {
    if self.entity_runtime.position(id) is Some(pos) && view.nearby(pos) &&
      brain.tick(view, self, player, id, pos, delta, emit) {
      return true
    }
    self.retire_wild(id)
    false
  })
}
