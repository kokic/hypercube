///|
struct EntityRuntime {
  entities : Map[String, EntityState]
  followers : Map[String, Follower]
}

///|
priv struct Follower {
  leader : EntityState
  actor : EntityState
  behind : Double
  above : Double
}

///|
fn Follower::sync(self : Follower) -> Unit {
  let origin = self.leader.position
  let yaw = self.leader.yaw
  self.actor.position = EntityPosition::new(
    origin.x - @math.cos(yaw) * self.behind,
    origin.y + self.above,
    origin.z - @math.sin(yaw) * self.behind,
  )
  self.actor.yaw = yaw
}

///|
pub fn EntityRuntime::follow(
  self : EntityRuntime,
  id : String,
  leader_id : String,
  behind~ : Double,
  above~ : Double,
) -> Unit {
  guard self.entities.get(leader_id) is Some(leader) &&
    self.entities.get(id) is Some(actor) else { return }
  let follower : Follower = { leader, actor, behind, above, }
  actor.movement = None
  follower.sync()
  self.followers[id] = follower
}

///|
pub fn EntityRuntime::following(self : EntityRuntime) -> Iter[(String, String)] {
  self.followers.values().map(pair => (pair.actor.id, pair.leader.id))
}

///|
pub fn EntityRuntime::new() -> EntityRuntime {
  { entities: {}, followers: {}, }
}

///|
pub fn EntityRuntime::spawn(self : EntityRuntime, spawn : EntitySpawn) -> Bool {
  guard !self.entities.contains(spawn.id) else { false }
  self.entities[spawn.id] = EntityState::new(spawn)
  true
}

///|
pub fn EntityRuntime::despawn(self : EntityRuntime, id : String) -> Unit {
  self.followers.retain((actor_id, pair) => actor_id != id && pair.leader.id != id)
  self.entities.remove(id)
}

///|
pub fn EntityRuntime::kind(self : EntityRuntime, id : String) -> EntityKind? {
  self.entities.get(id).map(entity => entity.kind)
}

///|
pub fn EntityRuntime::position(
  self : EntityRuntime,
  id : String,
) -> EntityPosition? {
  self.entities.get(id).map(entity => entity.position)
}

///|
pub fn EntityRuntime::turn_toward(
  self : EntityRuntime,
  id : String,
  target : EntityPosition,
  delta : Double,
) -> Unit {
  if self.entities.get(id) is Some(entity) &&
    target_yaw(entity.position, target) is Some(yaw) {
    entity.turn_toward(yaw, delta)
  }
}

///|
pub fn EntityRuntime::is_moving(self : EntityRuntime, id : String) -> Bool {
  self.entities.get(id) is Some(entity) &&
  entity.movement is Some(plan) &&
  plan.started
}

///|
pub fn EntityRuntime::is_at_or_moving_to(
  self : EntityRuntime,
  id : String,
  target : EntityPosition,
) -> Bool {
  guard self.entities.get(id) is Some(entity) else { false }
  let destination = entity.movement
    .bind(plan => plan.waypoints.last())
    .unwrap_or(entity.position)
  distance_to(destination, target) <= POSITION_EPSILON
}

///|
pub fn EntityRuntime::set_path(
  self : EntityRuntime,
  id : String,
  waypoints : Array[EntityPosition],
  approach~ : EntityPosition? = None,
) -> Bool {
  guard !self.followers.contains(id) && self.entities.get(id) is Some(entity) else {
    false
  }
  entity.set_path(waypoints, approach)
}

///|
pub fn EntityRuntime::cancel_movement(
  self : EntityRuntime,
  id : String,
) -> EntityEvent? {
  guard self.entities.get(id) is Some(entity) else { None }
  guard entity.movement is Some(_) else { None }
  entity.movement = None
  Some(EntityEvent::MovementCancelled(id))
}

///|
pub fn EntityRuntime::tick(
  self : EntityRuntime,
  delta : Double,
  paused~ : (String) -> Bool = _ => false,
) -> Array[EntityEvent] {
  let events = []
  for entity in self.entities.values() {
    guard entity.movement is Some(_) && !paused(entity.id) else { continue }
    events.append(entity.tick(delta))
  }
  for follower in self.followers.values() {
    follower.sync()
  }
  events
}

///|
pub fn EntityRuntime::snapshots(self : EntityRuntime) -> Array[EntitySnapshot] {
  self.entities.values().map(entity => entity.snapshot()).to_array()
}

///|
pub fn EntityRuntime::save_entities(self : EntityRuntime) -> Array[EntitySave] {
  self.entities
  .values()
  .filter(entity => !entity.kind.is_wild())
  .map(entity => entity.save())
  .to_array()
}

///|
pub fn EntityRuntime::restore_entities(
  self : EntityRuntime,
  saved_entities : Array[EntitySave],
) -> Unit {
  self.entities.clear()
  self.followers.clear()
  for saved in saved_entities {
    self.entities[saved.id] = EntityState::from_save(saved)
  }
}
