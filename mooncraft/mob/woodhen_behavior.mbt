///|
fn WildlifeView::woodhen_block(
  self : WildlifeView,
  node : PathNode,
  dy : Int32,
) -> UInt32? {
  @level.get_block_id(
    self.terrain.chunk_map,
    self.terrain.chunk_size,
    node.wx,
    node.wy + dy,
    node.wz,
  )
}

///|
fn WildlifeView::woodhen_perch(self : WildlifeView, node : PathNode) -> Bool {
  guard self.woodhen_block(node, 0) == Some(@schema.AIR_ID) &&
    self.woodhen_block(node, -1) is Some(id) &&
    @block.lookup_by_internal_id(id) is Some(floor) else {
    return false
  }
  match floor.name {
    "grass" | "dirt" | "sand" | "clay" | "classic.gravel" | "stone" => true
    _ => false
  }
}

///|
fn WildlifeView::woodhen_passage(
  self : WildlifeView,
  start : PathNode,
  goal : PathNode,
) -> Bool {
  guard self.woodhen_perch(goal) &&
    self.terrain.has_rendered_section(goal.wx, goal.wy - 1, goal.wz) else {
    return false
  }
  guard start.wy != goal.wy else { return true }
  // EntityRuntime crosses at the higher elevation, directly over the lower cell.
  let low = if start.wy < goal.wy { start } else { goal }
  self.woodhen_block(low, 1) == Some(@schema.AIR_ID)
}

///|
let woodhen_directions : FixedArray[(Int32, Int32)] = [
  (1, 0), (-1, 0), (0, 1), (0, -1),
]

///|
fn WildlifeView::woodhen_neighbor(
  self : WildlifeView,
  start : PathNode,
  dx : Int32,
  dz : Int32,
) -> PathNode? {
  for dy in [0, 1, -1] {
    let goal : PathNode = {
      wx: start.wx + dx,
      wy: start.wy + dy,
      wz: start.wz + dz,
    }
    if self.woodhen_passage(start, goal) {
      return Some(goal)
    }
  }
  None
}

///|
priv enum WoodhenActivity {
  Foraging(Double)
  Cornered(Double)
  Stepping(PathNode)
}

///|
priv struct WoodhenBrain {
  home : PathNode
  mut perch : PathNode
  mut activity : WoodhenActivity
  mut seed : UInt32
}

///|
fn WoodhenBrain::sample(self : WoodhenBrain) -> Double {
  self.seed += 0x9e3779b9U
  woodhen_mix(self.seed).to_double() / 4294967296.0
}

///|
fn WoodhenBrain::new(home : PathNode, seed : UInt32) -> WoodhenBrain {
  let delay = (seed % 1500).to_double() * 0.001
  { home, perch: home, activity: Foraging(delay), seed, }
}

///|
fn PathNode::woodhen_alert(
  self : PathNode,
  player : @entity.EntityPosition,
) -> Bool {
  let center = self.position()
  let dx = center.x - player.x
  let dz = center.z - player.z
  (center.y - player.y).abs() <= 2.0 && dx * dx + dz * dz < 3.5 * 3.5
}

///|
priv struct WoodhenStep {
  goal : PathNode
  score : Double
}

///|
fn WoodhenBrain::choose_step(
  self : WoodhenBrain,
  view : WildlifeView,
  fleeing : Bool,
) -> PathNode? {
  let center = self.perch.position()
  let mut best : WoodhenStep? = None
  for (dx, dz) in woodhen_directions {
    guard view.woodhen_neighbor(self.perch, dx, dz) is Some(goal) else { continue }
    let score = if fleeing {
      let away = (center.x - view.player.x) * dx.to_double() +
        (center.z - view.player.z) * dz.to_double()
      guard away >= 0.0 else { continue }
      away + self.sample() * 0.25
    } else {
      guard !goal.woodhen_alert(view.player) else { continue }
      let x = (goal.wx - self.home.wx).to_double()
      let z = (goal.wz - self.home.wz).to_double()
      self.sample() - 0.025 * (x * x + z * z)
    }
    if best.map_or(true, step => score > step.score) {
      best = Some({ goal, score, })
    }
  }
  best.map(step => step.goal)
}

///|
fn WoodhenBrain::tick(
  self : WoodhenBrain,
  view : WildlifeView,
  runtime : @entity.EntityRuntime,
  id : String,
  delta : Double,
) -> Bool {
  if self.activity is Stepping(goal) {
    if runtime.is_moving(id) {
      return view.woodhen_perch(self.perch) &&
        view.woodhen_passage(self.perch, goal)
    }
    self.perch = goal
    // Favor short pauses but let the longer rests reach the idle wing flutter.
    let pause = self.sample()
    self.activity = Foraging(0.45 + pause * pause * 5.2)
  }
  guard view.woodhen_perch(self.perch) else { return false }
  let fleeing = self.perch.woodhen_alert(view.player)
  match self.activity {
    Foraging(left) if !fleeing && left > delta => {
      self.activity = Foraging(left - delta)
      return true
    }
    Cornered(left) if left > delta => {
      self.activity = Cornered(left - delta)
      return true
    }
    _ => ()
  }
  guard self.choose_step(view, fleeing) is Some(goal) else {
    self.activity = Cornered(0.35)
    return true
  }
  guard runtime.set_path(id, [goal.position()]) else { return false }
  self.activity = Stepping(goal)
  true
}
