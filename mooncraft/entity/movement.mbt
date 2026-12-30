///|
const POSITION_EPSILON : Double = 0.00001

///|
priv struct MovementPlan {
  waypoints : Array[EntityPosition]
  mut next_index : Int32
  mut started : Bool
}

///|
priv struct EntityState {
  id : String
  kind : EntityKind
  mut position : EntityPosition
  mut yaw : Double
  render_y_offset : Double
  move_speed : Double
  turn_speed : Double
  upside_down : Bool
  mut movement : MovementPlan?
}

///|
fn EntityState::new(spawn : EntitySpawn) -> EntityState {
  {
    id: spawn.id,
    kind: spawn.kind,
    position: spawn.position,
    yaw: spawn.yaw,
    render_y_offset: spawn.render_y_offset,
    move_speed: spawn.move_speed,
    turn_speed: spawn.turn_speed,
    upside_down: spawn.upside_down,
    movement: None,
  }
}

///|
fn distance_to(a : EntityPosition, b : EntityPosition) -> Double {
  let dx = b.x - a.x
  let dy = b.y - a.y
  let dz = b.z - a.z
  (dx * dx + dy * dy + dz * dz).sqrt()
}

///|
fn target_yaw(a : EntityPosition, b : EntityPosition) -> Double? {
  let dx = b.x - a.x
  let dz = b.z - a.z
  guard dx.abs() > POSITION_EPSILON || dz.abs() > POSITION_EPSILON else { None }
  Some(@math.atan2(dz, dx))
}

///|
fn shortest_angle_delta(current : Double, target : Double) -> Double {
  let full_turn = @math.PI * 2.0
  let mut delta = target - current
  while delta > @math.PI {
    delta -= full_turn
  }
  while delta < -@math.PI {
    delta += full_turn
  }
  delta
}

///|
fn EntityState::turn_toward(
  self : EntityState,
  target : Double,
  delta : Double,
) -> Unit {
  let angle = shortest_angle_delta(self.yaw, target)
  let max_turn = self.turn_speed * delta
  if angle.abs() <= max_turn {
    self.yaw = target
  } else if angle > 0.0 {
    self.yaw += max_turn
  } else {
    self.yaw -= max_turn
  }
}

///|
fn EntityPosition::lerp(
  self : EntityPosition,
  target : EntityPosition,
  ratio : Double,
) -> EntityPosition {
  EntityPosition::new(
    self.x + (target.x - self.x) * ratio,
    self.y + (target.y - self.y) * ratio,
    self.z + (target.z - self.z) * ratio,
  )
}

///|
pub fn EntityPosition::step_corner(
  self : EntityPosition,
  target : EntityPosition,
) -> EntityPosition {
  if self.y < target.y {
    EntityPosition::new(self.x, target.y, self.z)
  } else {
    EntityPosition::new(target.x, self.y, target.z)
  }
}

///|
fn EntityState::advance(
  self : EntityState,
  plan : MovementPlan,
  delta : Double,
) -> Array[EntityEvent] {
  let events = []
  for remaining = delta; remaining > 0.0; {
    let index = plan.next_index
    guard plan.waypoints.get(index) is Some(target) else { break }
    let start = if index == 0 {
      self.position
    } else {
      plan.waypoints[index - 1]
    }
    // The search clears the column over the lower cell. Cross at the higher
    // elevation, spending the original straight-line duration on both legs.
    let (corner, speed) = if self.kind is Mob(_) && start.y != target.y {
      let speed = if index == 0 {
        self.move_speed
      } else {
        let bend = start.step_corner(target)
        let length = distance_to(start, bend) + distance_to(bend, target)
        self.move_speed * length / distance_to(start, target)
      }
      (self.position.step_corner(target), speed)
    } else {
      (self.position, self.move_speed)
    }
    let first = distance_to(self.position, corner)
    let second = distance_to(corner, target)
    let distance = first + second
    let duration = distance / speed
    if target_yaw(start, target) is Some(yaw) {
      self.turn_toward(yaw, remaining.min(duration))
    }
    let travel = speed * remaining
    if travel + POSITION_EPSILON < distance {
      self.position = if travel < first {
        self.position.lerp(corner, travel / first)
      } else {
        corner.lerp(target, (travel - first) / second)
      }
      break
    }
    self.position = target
    if index > 0 {
      events.push(EntityEvent::WaypointReached(self.id, index - 1))
    }
    plan.next_index += 1
    continue remaining - duration
  }
  if plan.next_index >= plan.waypoints.length() {
    self.movement = None
    events.push(EntityEvent::MovementCompleted(self.id))
  }
  events
}

///|
fn EntityState::set_path(
  self : EntityState,
  waypoints : Array[EntityPosition],
  approach : EntityPosition?,
) -> Bool {
  guard self.move_speed > 0.0 && !waypoints.is_empty() else { false }
  let (origin, next_index) = match approach {
    Some(origin) => (origin, 0)
    None => (self.position, 1)
  }
  self.movement = Some({
    waypoints: [origin, ..waypoints],
    next_index,
    started: false,
  })
  true
}

///|
fn EntityState::snapshot(self : EntityState) -> EntitySnapshot {
  {
    id: self.id,
    kind: self.kind,
    position: self.position,
    yaw: self.yaw,
    render_y_offset: self.render_y_offset,
    upside_down: self.upside_down,
  }
}

///|
fn EntityState::save(self : EntityState) -> EntitySave {
  let movement : EntityMovementSave? = self.movement.map((plan : MovementPlan) => {
    waypoints: plan.waypoints.copy(),
    next_index: plan.next_index,
    started: plan.started,
  })
  {
    id: self.id,
    kind: self.kind,
    position: self.position,
    yaw: self.yaw,
    render_y_offset: self.render_y_offset,
    move_speed: self.move_speed,
    turn_speed: self.turn_speed,
    upside_down: self.upside_down,
    movement,
  }
}

///|
fn EntityState::from_save(save : EntitySave) -> EntityState {
  let movement : MovementPlan? = save.movement.bind(snapshot => {
    guard snapshot.waypoints.length() >= 2 &&
      snapshot.next_index >= 0 &&
      snapshot.next_index < snapshot.waypoints.length() else {
      return None
    }
    Some({
      waypoints: snapshot.waypoints.copy(),
      next_index: snapshot.next_index,
      started: snapshot.started,
    })
  })
  {
    id: save.id,
    kind: save.kind,
    position: save.position,
    yaw: save.yaw,
    render_y_offset: save.render_y_offset,
    move_speed: save.move_speed,
    turn_speed: save.turn_speed,
    upside_down: save.upside_down,
    movement,
  }
}

///|
fn EntityState::tick(self : EntityState, delta : Double) -> Array[EntityEvent] {
  guard self.movement is Some(plan) else { [] }
  let events : Array[EntityEvent] = []
  if !plan.started {
    plan.started = true
    events.push(EntityEvent::MovementStarted(self.id))
  }
  events.append(self.advance(plan, delta))
  events
}
