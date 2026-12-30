///|
const PATH_SEARCH_EXPANSIONS_PER_TICK : Int32 = 96

///|
priv struct NavigationRequest {
  chunk_map : @hashmap.HashMap[String, Array[UInt32]]
  size : Int32
  goal : PathNode
  height : Int32
}

///|
pub fn MobRuntime::save_entities(
  self : MobRuntime,
) -> Array[@entity.EntitySave] {
  self.entity_runtime.save_entities()
}

///|
fn MobRuntime::reset(self : MobRuntime) -> Unit {
  self.entity_runtime.restore_entities([])
  self.commandable.clear()
  self.navigation_requests.clear()
  self.path_searches.clear()
  self.pending_spawns.clear()
  self.pending_despawns.clear()
  self.wildlife = WoodhenHabitat::new()
  self.rockshells = RockshellHabitat::new()
  self.animation_requests.clear()
  self.zombie_attack_remaining = 0.0
}

///|
fn find_standable_y(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  height : Int32,
) -> Int32 {
  for dy in 0..<4 {
    let candidate = wy - dy
    guard is_walkable(chunk_map, size, wx, candidate, wz, height) else {
      continue
    }
    return candidate
  }
  wy
}

///|
fn PathNode::position(self : PathNode) -> @entity.EntityPosition {
  @entity.EntityPosition::new(
    self.wx.to_double() + 0.5,
    self.wy.to_double(),
    self.wz.to_double() + 0.5,
  )
}

///|
pub fn MobRuntime::request_mob_navigation(
  self : MobRuntime,
  id : String,
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  target_wx : Int32,
  target_wy : Int32,
  target_wz : Int32,
) -> Unit {
  let goal : PathNode = { wx: target_wx, wy: target_wy + 1, wz: target_wz, }
  guard self.commandable.get(id) is Some(orders) else { return }
  let unchanged = match self.path_searches.get(id) {
    Some(search) => search.goal == goal
    None => self.entity_runtime.is_at_or_moving_to(id, goal.position())
  }
  if unchanged {
    // The last request wins even if it restores the goal before the next tick.
    self.navigation_requests.remove(id)
  } else {
    self.navigation_requests[id] = { chunk_map, size, goal, height: orders.height, }
  }
}

///|
fn MobRuntime::start_path_search(
  self : MobRuntime,
  entity_id : String,
  request : NavigationRequest,
) -> Unit {
  self.path_searches.remove(entity_id)
  guard self.entity_runtime.position(entity_id) is Some(position) else {
    return
  }
  let goal = request.goal
  guard is_walkable(
    request.chunk_map,
    request.size,
    goal.wx,
    goal.wy,
    goal.wz,
    request.height,
  ) else {
    return
  }
  let start_wx = position.x.floor().to_int()
  let start_wz = position.z.floor().to_int()
  let start_wy = find_standable_y(
    request.chunk_map,
    request.size,
    start_wx,
    position.y.floor().to_int(),
    start_wz,
    request.height,
  )
  self.path_searches[entity_id] = PathSearch::new(
    request.chunk_map,
    request.size,
    { wx: start_wx, wy: start_wy, wz: start_wz, },
    goal,
    height=request.height,
  )
}

///|
fn MobRuntime::start_pending_path_searches(self : MobRuntime) -> Unit {
  let requests = self.navigation_requests
    .keys()
    .to_array()
    .map(entity_id => (entity_id, self.navigation_requests[entity_id]))
  self.navigation_requests.clear()
  for request_entry in requests {
    let (entity_id, request) = request_entry
    self.start_path_search(entity_id, request)
  }
}

///|
fn MobRuntime::apply_found_path(
  self : MobRuntime,
  entity_id : String,
  nodes : Array[PathNode],
) -> Unit {
  let (waypoints, approach) = match nodes {
    [] => return
    [goal] => {
      // Entering the goal cell doesn't imply reaching its center.
      let center = goal.position()
      guard !self.entity_runtime.is_at_or_moving_to(entity_id, center) else {
        return
      }
      ([center], None)
    }
    [start, next, ..] => {
      guard self.entity_runtime.position(entity_id) is Some(pos) else { return }
      // A new route can interrupt a step in midair, or a walk partly under
      // a beam. Use the cleared start column for any landing or new lift.
      let center = start.position()
      let land = pos.y > start.wy.max(next.wy).to_double()
      let align = pos.y < next.wy.to_double() &&
        (pos.x != center.x || pos.z != center.z)
      let approach = if land || align { Some(center) } else { None }
      (nodes[1:].map(PathNode::position), approach)
    }
  }
  ignore(self.entity_runtime.set_path(entity_id, waypoints, approach~))
}

///|
fn MobRuntime::tick_ai(self : MobRuntime) -> Array[@entity.EntityEvent] {
  self.start_pending_path_searches()
  let events = []
  let entity_ids = self.path_searches.keys().to_array()
  for entity_id in entity_ids {
    guard self.path_searches.get(entity_id) is Some(search) else { continue }
    match search.advance(PATH_SEARCH_EXPANSIONS_PER_TICK) {
      InProgress => ()
      Found(path) => {
        self.path_searches.remove(entity_id)
        if self.entity_runtime.cancel_movement(entity_id) is Some(event) {
          events.push(event)
        }
        self.apply_found_path(entity_id, path)
      }
      Unreachable => {
        self.path_searches.remove(entity_id)
        @ffi.console_err("Cannot find a path for \{entity_id}")
      }
    }
  }
  events
}
