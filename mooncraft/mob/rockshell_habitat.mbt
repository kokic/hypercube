///|
fn WildlifeView::rockshell_clearance(
  self : WildlifeView,
  node : PathNode,
) -> Bool {
  let { wx, wy, wz } = node
  let terrain = self.terrain
  let chunks = terrain.chunk_map
  let size = terrain.chunk_size
  terrain.world.contains_y(wy - 1) && terrain.world.contains_y(wy + 1) &&
  @level.get_block_id(chunks, size, wx, wy - 1, wz) is Some(floor) &&
  @block.has_full_face(floor, PosY) &&
  @level.get_block_id(chunks, size, wx, wy, wz) == Some(@schema.AIR_ID) &&
  @level.get_block_id(chunks, size, wx, wy + 1, wz) == Some(@schema.AIR_ID)
}

///|
fn WildlifeView::rockshell_landing(
  self : WildlifeView,
  from : @entity.EntityPosition,
  goal : PathNode,
) -> Bool {
  let { wx, wy, wz } = goal
  let terrain = self.terrain
  terrain.has_rendered_section(wx, wy - 1, wz) &&
  @level.get_block_id(terrain.chunk_map, terrain.chunk_size, wx, wy - 1, wz)
    is Some(floor) && @block.has_full_face(floor, PosY) &&
  self.clear_step(rockshell_body, from, goal.position())
}

///|
let rockshell_stone : UInt32 = @block.lookup_by_name("stone").unwrap().internal_id()

///|
let rockshell_deepslate : UInt32 = @block.lookup_by_name("deepslate").unwrap().internal_id()

///|
fn rockshell_rock(id : UInt32) -> Bool {
  id == rockshell_stone || id == rockshell_deepslate
}

///|
// The floor and two air cells come from the resident column, which already
// includes saved edits. Require a natural pocket, not just a roof in the dark.
fn WildlifeView::rockshell_shelter(self : WildlifeView, node : PathNode) -> Bool {
  let terrain = self.terrain
  let { wx, wy, wz } = node
  guard terrain.is_dark(wx, wy, wz) && terrain.is_dark(wx, wy + 1, wz) &&
    terrain.has_rendered_section(wx, wy - 1, wz) else { return false }
  // A built wall can enclose untouched cave air. Keep the entrance and its
  // immediate surroundings clear of construction as well as excavation.
  for x in (wx - 1)..<=(wx + 1) {
    for z in (wz - 1)..<=(wz + 1) {
      for y in (wy - 1)..<=(wy + 1) {
        if terrain.has_block_edit(x, y, z) { return false }
      }
    }
  }
  for y in (wy + 2)..<=(wy + 32).min(terrain.world.max_y()) {
    guard @level.get_block_id(terrain.chunk_map, terrain.chunk_size, wx, y, wz)
      is Some(id) else { return false }
    if id != @schema.AIR_ID {
      return rockshell_rock(id) && !terrain.has_block_edit(wx, y, wz)
    }
  }
  false
}

///|
fn WildlifeView::rockshell_home(
  self : WildlifeView,
  cx : Int32,
  cz : Int32,
  seed : UInt32,
  player : @player.PlayerRuntime,
) -> PathNode? {
  let terrain = self.terrain
  let size = terrain.chunk_size
  let area = size * size
  let x = cx * size
  let z = cz * size
  let player_y = self.player.y.floor().to_int()
  let start = (wildlife_mix(seed) % area.reinterpret_as_uint()).reinterpret_as_int()
  // Prefer the player's cave level. Resolve adjacent slices once per height,
  // including when the two air cells straddle a vertical chunk boundary.
  for step in 0..<=16 {
    let wy = player_y + (if step % 2 == 0 { step / 2 } else { -(step + 1) / 2 })
    guard terrain.world.contains_y(wy - 1) && terrain.world.contains_y(wy + 2) else {
      continue
    }
    let floor = @level.BlockAddress::new(size, x, wy - 1, z)
    let feet = @level.BlockAddress::new(size, x, wy, z)
    let head = @level.BlockAddress::new(size, x, wy + 1, z)
    guard terrain.chunk_map.get(floor.chunk_key()) is Some(ground) &&
      terrain.chunk_map.get(feet.chunk_key()) is Some(lower) &&
      terrain.chunk_map.get(head.chunk_key()) is Some(upper) else { return None }
    // The stride is coprime to size², so even narrow tunnels get a visit.
    for i in 0..<area {
      let cell = (start + i * (size * 5 + 1)) % area
      guard lower[feet.y * area + cell] == @schema.AIR_ID &&
        upper[head.y * area + cell] == @schema.AIR_ID &&
        rockshell_rock(ground[floor.y * area + cell]) else { continue }
      let node : PathNode = { wx: x + cell % size, wy, wz: z + cell / size, }
      guard self.rockshell_range(node, player) && self.rockshell_shelter(node) else {
        continue
      }
      if wildlife_directions.any(direction => {
        let (dx, dz) = direction
        self.rockshell_clearance({ wx: node.wx + dx, wy, wz: node.wz + dz, })
      }) {
        return Some(node)
      }
    }
  }
  None
}
