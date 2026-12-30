///|
priv struct WoodhenHabitat {
  residents : Map[String, WoodhenBrain]
  mut survey_cell : Int32
  mut survey_delay : Double
}

///|
fn WoodhenHabitat::new() -> WoodhenHabitat {
  { residents: {}, survey_cell: 4, survey_delay: 0.5, }
}

///|
fn woodhen_mix(seed : UInt32) -> UInt32 {
  let a = (seed ^ (seed >> 16)) * 0x7feb352dU
  let b = (a ^ (a >> 15)) * 0x846ca68bU
  b ^ (b >> 16)
}

///|
let woodhen_grass_id : UInt32 = @block.lookup_by_name("grass").unwrap().internal_id()

///|
fn WildlifeView::woodhen_home(
  self : WildlifeView,
  cx : Int32,
  cz : Int32,
  seed : UInt32,
) -> PathNode? {
  let terrain = self.terrain
  let size = terrain.chunk_size
  // Streaming publishes whole columns, including saved edits, in one step.
  let key = @level.chunk_key_by_chunk_xyz(cx, terrain.chunk_min_y, cz)
  guard terrain.chunk_map.contains(key) else { return None }
  // Visit each quadrant once, staying two blocks inside the column edges.
  let span = size / 2 - 2
  for attempt in 0..<4 {
    let quadrant = ((seed >> 30).reinterpret_as_int() + attempt) % 4
    let sample = woodhen_mix(seed + attempt.reinterpret_as_uint() * 0x9e3779b9U)
    let x = 2 + quadrant % 2 * span + (sample & 0xffffU).reinterpret_as_int() % span
    let z = 2 + quadrant / 2 * span + (sample >> 16).reinterpret_as_int() % span
    guard @level.find_surface_y(
      terrain.chunk_map, size, terrain.chunk_min_y, terrain.chunk_max_y,
      cx, cz, x, z,
    ) is Some(y) else { continue }
    let node : PathNode = { wx: cx * size + x, wy: y + 1, wz: cz * size + z, }
    guard terrain.world.contains_y(node.wy) &&
      self.woodhen_floor(node) == Some(woodhen_grass_id) else { continue }
    return Some(node)
  }
  None
}

///|
fn WildlifeView::woodhen_distance_squared(
  self : WildlifeView,
  pos : @entity.EntityPosition,
) -> Double {
  let dx = pos.x - self.player.x
  let dy = pos.y - self.player.y
  let dz = pos.z - self.player.z
  dx * dx + dy * dy + dz * dz
}

///|
fn MobRuntime::tick_woodhens(
  self : MobRuntime,
  view : WildlifeView,
  delta : Double,
) -> Unit {
  let terrain = view.terrain
  let size = terrain.chunk_size
  let center = @level.BlockAddress::new(
    size, view.player.x.floor().to_int(), 0, view.player.z.floor().to_int(),
  )
  let habitat = self.wildlife
  let radius = terrain.render_distance()
  habitat.residents.retain((id, brain) => {
    if self.entity_runtime.position(id) is Some(pos) &&
      view.woodhen_distance_squared(pos) <= 32.0 * 32.0 {
      let current = @level.BlockAddress::new(
        size, pos.x.floor().to_int(), 0, pos.z.floor().to_int(),
      )
      if (current.cx - center.cx).abs() <= radius &&
        (current.cz - center.cz).abs() <= radius &&
        brain.tick(view, self.entity_runtime, id, pos, delta) {
        return true
      }
    }
    self.retire_woodhen(id)
    false
  })
  // Survey one column at a time, starting in the middle of the nearby 3x3.
  habitat.survey_delay -= delta
  guard habitat.survey_delay <= 0.0 else { return }
  habitat.survey_delay = 0.25
  guard habitat.residents.length() < 6 else { return }
  let cell = if radius == 0 { 4 } else { habitat.survey_cell }
  habitat.survey_cell = (cell + 1) % 9
  let cx = center.cx + cell % 3 - 1
  let cz = center.cz + cell / 3 - 1
  let id = "woodhen:\{cx},\{cz}"
  guard !habitat.residents.contains(id) else { return }
  let seed = woodhen_mix(
    terrain.world.seed() + cx.reinterpret_as_uint() * 0x85ebca6bU +
    cz.reinterpret_as_uint() * 0xc2b2ae35U,
  )
  guard view.woodhen_home(cx, cz, seed) is Some(home) else { return }
  // Mesh timing and player distance gate admission, never the choice of home.
  // The wider retirement radius prevents churn near the survey boundary.
  let distance = view.woodhen_distance_squared(home.position())
  guard distance >= 5.0 * 5.0 && distance <= 26.0 * 26.0 &&
    view.woodhen_perch(home) &&
    terrain.has_rendered_section(home.wx, home.wy - 1, home.wz) &&
    woodhen_directions.any(direction => {
      let (dx, dz) = direction
      view.woodhen_neighbor(home, dx, dz) is Some(_)
    }) else { return }
  let yaw = seed.to_double() / 4294967296.0 * 2.0 * @math.PI
  if self.spawn_woodhen(id, home, yaw) {
    habitat.residents[id] = WoodhenBrain::new(home, seed)
  }
}
