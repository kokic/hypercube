///|
fn WildlifeView::woodhen_floor(self : WildlifeView, node : PathNode) -> UInt32? {
  @level.get_block_id(
    self.terrain.chunk_map,
    self.terrain.chunk_size,
    node.wx,
    node.wy - 1,
    node.wz,
  )
}

///|
// Each leg is axis-aligned. Sweep the folded wings (half a block wide)
// from the current position so closing a gate behind a bird cannot block it.
fn WildlifeView::woodhen_clear(
  self : WildlifeView,
  start : @entity.EntityPosition,
  end : @entity.EntityPosition,
) -> Bool {
  let min_x = start.x.min(end.x) - 0.25
  let max_x = start.x.max(end.x) + 0.25
  let min_y = start.y.min(end.y)
  let max_y = start.y.max(end.y) + 1.0
  let min_z = start.z.min(end.z) - 0.25
  let max_z = start.z.max(end.z) + 0.25
  let terrain = self.terrain
  for x in min_x.floor().to_int()..<max_x.ceil().to_int() {
    for y in min_y.floor().to_int()..<max_y.ceil().to_int() {
      for z in min_z.floor().to_int()..<max_z.ceil().to_int() {
        guard @level.get_block_id(terrain.chunk_map, terrain.chunk_size, x, y, z)
          is Some(id) else { return false }
        if id == @schema.AIR_ID { continue }
        guard @block.lookup_by_internal_id(id) is Some(block) &&
          !(block.shape is Liquid) else { return false }
        for box in block.collision_boxes() {
          if x.to_double() + box.min[0].to_double() < max_x &&
            x.to_double() + box.max[0].to_double() > min_x &&
            y.to_double() + box.min[1].to_double() < max_y &&
            y.to_double() + box.max[1].to_double() > min_y &&
            z.to_double() + box.min[2].to_double() < max_z &&
            z.to_double() + box.max[2].to_double() > min_z {
            return false
          }
        }
      }
    }
  }
  true
}

///|
fn WildlifeView::woodhen_perch(
  self : WildlifeView,
  node : PathNode,
  from~ : @entity.EntityPosition = node.position(),
) -> Bool {
  guard self.woodhen_floor(node) is Some(id) &&
    @block.lookup_by_internal_id(id) is Some(floor) &&
    floor.name is ("grass" | "dirt" | "sand" | "clay" | "classic.gravel" | "stone") else {
    return false
  }
  let target = node.position()
  if from.y == target.y {
    return self.woodhen_clear(from, target)
  }
  let corner = from.step_corner(target)
  self.woodhen_clear(from, corner) && self.woodhen_clear(corner, target)
}

///|
fn WildlifeView::woodhen_passage(
  self : WildlifeView,
  from : @entity.EntityPosition,
  goal : PathNode,
) -> Bool {
  self.woodhen_perch(goal, from~) &&
  self.terrain.has_rendered_section(goal.wx, goal.wy - 1, goal.wz)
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
    if self.woodhen_passage(start.position(), goal) {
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
  pos : @entity.EntityPosition,
  delta : Double,
) -> Bool {
  fn step_to(goal : PathNode) -> Bool {
    guard runtime.set_path(id, [goal.position()]) else { return false }
    self.activity = Stepping(goal)
    true
  }

  if self.activity is Stepping(goal) {
    if runtime.is_moving(id) {
      if view.woodhen_passage(pos, goal) {
        return true
      }
      // Keep the last landing until arrival. A blocked return has no
      // further retreat; never reverse again toward the rejected goal.
      guard goal != self.perch && view.woodhen_passage(pos, self.perch) else {
        return false
      }
      return step_to(self.perch)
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
  step_to(goal)
}
