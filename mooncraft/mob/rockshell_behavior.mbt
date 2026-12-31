///|
priv enum RockshellAction {
  Watching(Double)
  Pursuing(PathNode)
  WindingUp(@entity.EntityPosition, Double)
  Lunging(@entity.EntityPosition, Double)
  Staggered(Double, PathNode?)
}

///|
priv struct RockshellBrain {
  home : PathNode
  mut perch : PathNode
  mut action : RockshellAction
  mut health : Int32
}

///|
fn RockshellBrain::new(home : PathNode) -> RockshellBrain {
  { home, perch: home, action: Watching(0.0), health: 3, }
}

///|
pub enum CombatHit {
  Wounded
  Defeated(@player.DroppedItem)
}

///|
pub fn MobRuntime::strike(
  self : MobRuntime,
  target : CombatTarget,
  damage~ : Int32,
) -> CombatHit? {
  let id = target.id
  guard self.rockshells.residents.get(id) is Some(brain) else { return None }
  let step = match brain.action {
    Staggered(_, _) => return None
    Pursuing(goal) if self.is_moving(id) => Some(goal)
    Pursuing(goal) => {
      brain.perch = goal
      None
    }
    _ => None
  }
  if damage >= brain.health {
    self.rockshells.residents.remove(id)
    self.retire_wild(id)
    self.rockshells.survey_delay = 20.0
    let pos = target.position
    let drop = @player.DroppedItem::spawn_at(rockshell_loot, pos.x, pos.y, pos.z)
    return Some(Defeated(drop))
  }
  brain.health -= damage
  brain.action = Staggered(0.32, step)
  self.animation_requests[id] = Once(
    ROCKSHELL_HURT, rockshell_spec().idle_animation,
  )
  Some(Wounded)
}

///|
fn RockshellBrain::approach(
  self : RockshellBrain,
  view : WildlifeView,
) -> PathNode? {
  let origin = self.perch.position()
  let mut best = self.perch
  for (dx, dz) in wildlife_directions {
    let wx = self.perch.wx + dx
    let wz = self.perch.wz + dz
    let x = wx - self.home.wx
    let z = wz - self.home.wz
    guard x * x + z * z <= 9 * 9 else { continue }
    for dy in [0, 1, -1] {
      let wy = self.perch.wy + dy
      guard (wy - self.home.wy).abs() <= 3 else { continue }
      let goal : PathNode = { wx, wy, wz, }
      if view.distance_squared(goal.position()) < view.distance_squared(best.position()) &&
        view.rockshell_landing(origin, goal) {
        best = goal
      }
    }
  }
  if best == self.perch { None } else { Some(best) }
}

///|
// A player visible above a ledge is not necessarily in reach of the jaws.
fn WildlifeView::can_bite(
  self : WildlifeView,
  pos : @entity.EntityPosition,
) -> Bool {
  let dx = pos.x - self.player.x
  let dz = pos.z - self.player.z
  (pos.y - self.player.y).abs() <= 0.65 && dx * dx + dz * dz <= 1.15 * 1.15 &&
  self.rockshell_line_clear(pos, target_height=rockshell_body.height / 2.0)
}

///|
pub enum EncounterEvent {
  Windup(dx~ : Double, dz~ : Double)
  Bite(@player.BiteImpact)
}

///|
fn RockshellBrain::tick(
  self : RockshellBrain,
  view : WildlifeView,
  mobs : MobRuntime,
  player : @player.PlayerRuntime,
  id : String,
  pos : @entity.EntityPosition,
  delta : Double,
  emit : (EncounterEvent) -> Unit,
) -> Bool {
  let runtime = mobs.entity_runtime
  if self.action is Staggered(left, step) {
    if left > delta {
      self.action = Staggered(left - delta, step)
      return if step is Some(_) {
        view.clear_leg(rockshell_body, pos, pos)
      } else {
        view.rockshell_landing(pos, self.perch)
      }
    }
    if step is Some(goal) {
      self.action = Pursuing(goal)
      mobs.animation_requests[id] = Named(rockshell_spec().walk_animation)
    } else {
      self.action = Watching(0.0)
    }
  }
  if self.action is Pursuing(goal) {
    if runtime.is_moving(id) {
      if view.rockshell_landing(pos, goal) { return true }
      guard goal != self.perch && view.rockshell_landing(pos, self.perch) &&
        runtime.set_path(id, [self.perch.position()]) else { return false }
      self.action = Pursuing(self.perch)
      return true
    }
    self.perch = goal
    self.action = Watching(0.0)
  }
  guard view.rockshell_landing(pos, self.perch) else { return false }
  match self.action {
    Watching(left) if left > delta => {
      self.action = Watching(left - delta)
      return true
    }
    WindingUp(target, left) => {
      runtime.turn_toward(id, target, delta)
      if left > delta {
        self.action = WindingUp(target, left - delta)
      } else {
        self.action = Lunging(target, 0.1)
        mobs.animation_requests[id] = Once(
          ROCKSHELL_STRIKE, rockshell_spec().idle_animation,
        )
      }
      return true
    }
    Lunging(target, left) => {
      if left > delta {
        self.action = Lunging(target, left - delta)
        return true
      }
      // The lunge commits to the warned spot. Sidestepping, backing out or
      // putting a block between the jaws and the player all defeat the hit.
      if view.distance_squared(target) <= 0.8 * 0.8 && view.can_bite(pos) {
        if player.rockshell_bite(pos.x, pos.z) is Some(impact) {
          emit(Bite(impact))
        }
      }
      self.action = Watching(1.18)
      return true
    }
    _ => ()
  }
  self.action = Watching(0.18)
  guard view.distance_squared(pos) <= 7.0 * 7.0 else { return true }
  if view.can_bite(pos) {
    runtime.turn_toward(id, view.player, delta)
    self.action = WindingUp(view.player, 0.75)
    mobs.animation_requests[id] = Named(ROCKSHELL_WARN)
    emit(Windup(dx=pos.x - view.player.x, dz=pos.z - view.player.z))
  } else if view.rockshell_line_clear(pos, target_height=player.eye_height()) &&
    self.approach(view) is Some(goal) && runtime.set_path(id, [goal.position()]) {
    self.action = Pursuing(goal)
  }
  true
}
