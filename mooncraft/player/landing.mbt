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
  let body = PlayerCollider::{
    chunk_map: self.chunk_map,
    size: self.chunk_size,
    entity_height: self.entity_height,
    entity_radius: self.entity_radius,
  }
  let top = pos.y.to_double() + 1.0
  let center = [pos.x.to_double() + 0.5, top, pos.z.to_double() + 0.5]
  // Use the same footprint and contact face that stop a falling player.
  guard body.first_face(center, 1, top, -1.0, 0.0) is Some(hit) &&
    hit.face > pos.y.to_double() else { None }
  Some(hit.face)
}

///|
/// A loaded cot can still be unusable after building or pouring a bucket above it.
pub fn PlayerRuntime::camp_landing(
  self : PlayerRuntime,
  world : @level.World,
  pos : @schema.BlockPos,
) -> SpawnLanding? {
  let { x, y, z } = pos
  guard @level.get_block_id(self.chunk_map, self.chunk_size, x, y, z) is Some(id) &&
    @block.is_camp_cot(id) && self.support_height(pos) is Some(feet) else {
    return None
  }
  let position = [x.to_double() + 0.5, feet, z.to_double() + 0.5]
  let head = (feet + self.entity_height).ceil().to_int()
  for wy in (y + 1)..<head {
    guard world.contains_y(wy) else { break }
    guard @level.get_block_id(self.chunk_map, self.chunk_size, x, wy, z)
      is Some(above) && @block.lookup_by_internal_id(above) is Some(block) &&
      !(block.shape is Liquid) && !block.is_cactus() &&
      @block.can_place_block(
        above, position, self.entity_height, self.entity_radius, x, wy, z,
      ) else {
      return None
    }
  }
  Some({ position, })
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
