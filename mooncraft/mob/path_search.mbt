///|
const MAX_PATH_SEARCH_EXPANSIONS : Int32 = 4096

///|
priv struct SearchOpenEntry {
  node : PathNode
  key : String
  cost : Double
  priority : Double
}

///|
priv enum PathSearchResult {
  InProgress
  Found(Array[PathNode])
  Unreachable
}

///|
priv struct PathSearch {
  chunk_map : @hashmap.HashMap[String, Array[UInt32]]
  size : Int32
  goal : PathNode
  height : Int32
  open : Array[SearchOpenEntry]
  costs : @hashmap.HashMap[String, Double]
  parents : @hashmap.HashMap[String, String]
  nodes : @hashmap.HashMap[String, PathNode]
  mut expanded : Int32
}

///|
fn PathSearch::new(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  start : PathNode,
  goal : PathNode,
  height~ : Int32 = 2,
) -> PathSearch {
  let key = pos_key(start.wx, start.wy, start.wz)
  let open = [
    { node: start, key, cost: 0.0, priority: start.heuristic_to(goal), },
  ]
  let costs : @hashmap.HashMap[String, Double] = @hashmap.HashMap([])
  costs[key] = 0.0
  let nodes : @hashmap.HashMap[String, PathNode] = @hashmap.HashMap([])
  nodes[key] = start
  {
    chunk_map,
    size,
    goal,
    height,
    open,
    costs,
    parents: @hashmap.HashMap([]),
    nodes,
    expanded: 0,
  }
}

///|
fn PathSearch::best_open_index(self : PathSearch) -> Int32? {
  guard !self.open.is_empty() else { None }
  let mut best = 0
  for index in 1..<self.open.length() {
    let candidate = self.open[index]
    let current = self.open[best]
    if candidate.priority < current.priority ||
      (candidate.priority == current.priority && candidate.cost < current.cost) {
      best = index
    }
  }
  Some(best)
}

///|
fn PathNode::heuristic_to(self : PathNode, goal : PathNode) -> Double {
  // A step can cover one horizontal block and one vertical block together.
  let horizontal = (self.wx - goal.wx).abs() + (self.wz - goal.wz).abs()
  horizontal.max((self.wy - goal.wy).abs()).to_double()
}

///|
fn PathSearch::neighbors(
  self : PathSearch,
  node : PathNode,
) -> Array[(PathNode, Double)] {
  let neighbors = []
  for direction in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
    let (dx, dz) = direction
    let wx = node.wx + dx
    let wz = node.wz + dz
    for step in [(node.wy, 1.0), (node.wy + 1, 1.5), (node.wy - 1, 1.2)] {
      let (wy, cost) = step
      guard is_walkable(self.chunk_map, self.size, wx, wy, wz, self.height) else {
        continue
      }
      let next = PathNode::{ wx, wy, wz, }
      if node.wy != wy {
        // The step sweeps one extra cell above the lower endpoint,
        // even when the moving body is only one block tall.
        let low = if node.wy < wy { node } else { next }
        let overhead = @level.get_block_id(
          self.chunk_map,
          self.size,
          low.wx,
          low.wy + self.height,
          low.wz,
        )
        guard overhead.map_or(false, is_passable) else {
          continue
        }
      }
      neighbors.push((next, cost))
    }
  }
  neighbors
}

///|
fn PathSearch::reconstruct(
  self : PathSearch,
  goal_key : String,
) -> Array[PathNode] {
  let path = [self.nodes[goal_key]]
  let mut key = goal_key
  while self.parents.contains(key) {
    key = self.parents[key]
    path.push(self.nodes[key])
  }
  path.rev_in_place()
  path
}

///|
fn PathSearch::advance(self : PathSearch, budget : Int32) -> PathSearchResult {
  for _ in 0..<budget {
    guard self.expanded < MAX_PATH_SEARCH_EXPANSIONS else { return Unreachable }
    guard self.best_open_index() is Some(index) else { return Unreachable }
    let entry = self.open.remove(index)
    guard self.costs.get(entry.key) is Some(best_cost) else { continue }
    guard entry.cost == best_cost else { continue }
    self.expanded += 1
    guard entry.node != self.goal else {
      return Found(self.reconstruct(entry.key))
    }
    for neighbor in self.neighbors(entry.node) {
      let (next, step_cost) = neighbor
      let key = pos_key(next.wx, next.wy, next.wz)
      let cost = entry.cost + step_cost
      let should_update = self.costs
        .get(key)
        .map_or(true, previous => cost < previous)
      guard should_update else { continue }
      self.parents[key] = entry.key
      self.costs[key] = cost
      self.nodes[key] = next
      self.open.push({
        node: next,
        key,
        cost,
        priority: cost + next.heuristic_to(self.goal),
      })
    }
  }
  if self.open.is_empty() {
    Unreachable
  } else {
    InProgress
  }
}
