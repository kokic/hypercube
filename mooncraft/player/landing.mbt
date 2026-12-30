///|
pub fn PlayerRuntime::camp_spawn(self : PlayerRuntime) -> @schema.BlockPos? {
  self.camp_spawn
}

///|
pub fn PlayerRuntime::set_camp_spawn(
  self : PlayerRuntime,
  pos : @schema.BlockPos?,
) -> Unit {
  self.camp_spawn = pos
}

///|
struct SpawnLanding {
  position : Array[Double]
}

///|
fn PlayerRuntime::support_height(
  self : PlayerRuntime,
  pos : @schema.BlockPos,
) -> Double? {
  let body = self.collider()
  let top = pos.y.to_double() + 1.0
  let center = [pos.x.to_double() + 0.5, top, pos.z.to_double() + 0.5]
  // Use the same footprint and contact face that stop a falling player.
  guard body.first_face(center, 1, top, -1.0, 0.0) is Some(hit) &&
    hit.face > pos.y.to_double() else { None }
  Some(hit.face)
}

///|
/// Include the supporting cell: its top may be a cactus or a partial block.
fn PlayerRuntime::stand_on(
  self : PlayerRuntime,
  world : @level.World,
  support : @schema.BlockPos,
  feet : Double,
) -> SpawnLanding? {
  let { x, y, z } = support
  let position = [x.to_double() + 0.5, feet, z.to_double() + 0.5]
  let head = (feet + self.entity_height).ceil().to_int()
  for wy in y..<head {
    guard world.contains_y(wy) else { break }
    guard @level.get_block_id(self.chunk_map, self.chunk_size, x, wy, z)
      is Some(id) && @block.lookup_by_internal_id(id) is Some(block) &&
      !(block.shape is Liquid) && !block.is_cactus() &&
      @level.bounds_at(block, self.chunk_map, self.chunk_size, x, wy, z)
      .fits(position, self.entity_height, self.entity_radius, x, wy, z) else {
      return None
    }
  }
  Some({ position, })
}

///|
/// Bound recovery to the local terrain. The world spawn surface may be far
/// away or many floors above a player who saved underground.
const RECOVERY_RADIUS : Int32 = @level.CHUNK_X_SIZE / 2

///|
fn PlayerRuntime::nearby_berth(
  self : PlayerRuntime,
  prepare : (@schema.BlockPos) -> Bool,
) -> Array[Double]? {
  let hull = self.skiff_collider()
  let x = self.position[0].floor().to_int()
  let y = self.position[1]
  let z = self.position[2].floor().to_int()
  for distance in 0..<=RECOVERY_RADIUS {
    for dx in -distance..<=distance {
      let remaining = distance - dx.abs()
      for dz in -remaining..<=remaining {
        guard dz.abs() == remaining else { continue }
        let cell = @schema.BlockPos(x + dx, y.floor().to_int(), z + dz)
        guard prepare(cell) else { continue }
        let pos = [cell.x.to_double() + 0.5, y, cell.z.to_double() + 0.5]
        if hull.skiff_berth(pos) is Clear {
          return Some(pos)
        }
      }
    }
  }
  None
}

///|
fn PlayerRuntime::nearby_landing(
  self : PlayerRuntime,
  world : @level.World,
  prepare : (@schema.BlockPos) -> Bool,
) -> SpawnLanding? {
  let x = self.position[0].floor().to_int()
  let y = self.position[1].round().to_int() - 1
  let z = self.position[2].floor().to_int()
  // Count vertical distance too, so a nearby doorway beats a distant roof.
  for distance in 0..<=RECOVERY_RADIUS {
    for dx in -distance..<=distance {
      let remaining = distance - dx.abs()
      for dz in -remaining..<=remaining {
        let dy = remaining - dz.abs()
        for wy in [y + dy, y - dy] {
          let support = @schema.BlockPos(x + dx, wy, z + dz)
          if prepare(support) && self.support_height(support) is Some(feet) &&
            self.stand_on(world, support, feet) is Some(site) {
            return Some(site)
          }
          if dy == 0 {
            break
          }
        }
      }
    }
  }
  None
}

///|
/// Binding requires clear space on the cot itself. Only respawning may
/// load and try the four adjoining columns when that space is obstructed.
pub fn PlayerRuntime::camp_landing(
  self : PlayerRuntime,
  world : @level.World,
  pos : @schema.BlockPos,
  prepare_side? : (@schema.BlockPos) -> Bool,
) -> SpawnLanding? {
  let { x, y, z } = pos
  guard @level.get_block_id(self.chunk_map, self.chunk_size, x, y, z) is Some(id) &&
    @block.is_camp_cot(id) && self.support_height(pos) is Some(feet) else {
    return None
  }
  if self.stand_on(world, pos, feet) is Some(site) {
    return Some(site)
  }
  guard prepare_side is Some(prepare) else { return None }
  let body = self.collider(height=self.entity_height)
  // Sweep from the cot centre to catch partitions on either side of the
  // shared edge. A solid cap already covering the centre has no entering
  // face on this path. Ignore the cot frame and bolster, not the cell above.
  let query : CollisionQuery = (collider, wx, wy, wz) => {
    if wx == x && wy == y && wz == z {
      []
    } else {
      collider.block_boxes_at(wx, wy, wz)
    }
  }
  for (dx, dz) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
    let side = @schema.BlockPos(x + dx, y, z + dz)
    guard prepare(side) else { continue }
    for wy in [y, y - 1] {
      let support = @schema.BlockPos(side.x, wy, side.z)
      guard world.contains_y(wy) && self.support_height(support) is Some(height) &&
        (height - feet).abs() <= STEP_HEIGHT &&
        self.stand_on(world, support, height) is Some(site) else { continue }
      let axis = if dx == 0 { 2 } else { 0 }
      let delta = if dx < 0 || dz < 0 { -1.0 } else { 1.0 }
      let start = site.position[axis] - delta
      if body.first_face(site.position, axis, start, delta, 0.0, query~) is None {
        return Some(site)
      }
    }
  }
  None
}

///|
/// Probe the current surface, not the height from before saved edits were applied.
pub fn PlayerRuntime::world_landing(
  self : PlayerRuntime,
  x : Int32,
  z : Int32,
  chunk_min_y : Int32,
  chunk_max_y : Int32,
) -> SpawnLanding? {
  let address = @level.BlockAddress::new(self.chunk_size, x, 0, z)
  guard @level.find_surface_y(
    self.chunk_map, self.chunk_size, chunk_min_y, chunk_max_y,
    address.cx, address.cz, address.x, address.z,
  ) is Some(surface) else { return None }
  // The top voxel may be a plant or torch. Descend only through layers that
  // are harmless and leave the entire centred player's footprint clear.
  for y = surface; y >= self.world_min_y; {
    guard @level.get_block_id(self.chunk_map, self.chunk_size, x, y, z) is Some(id) else {
      return None
    }
    guard id != @schema.AIR_ID else { continue y - 1 }
    guard @block.lookup_by_internal_id(id) is Some(block) &&
      !block.is_cactus() && !(block.shape is Liquid) else { return None }
    guard self.support_height(@schema.BlockPos(x, y, z)) is Some(_) else {
      continue y - 1
    }
    let height = (y + SPAWN_SURFACE_OFFSET).to_double()
    return Some({ position: [x.to_double() + 0.5, height, z.to_double() + 0.5], })
  } nobreak {
    None
  }
}
