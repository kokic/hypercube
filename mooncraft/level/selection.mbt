///|
pub(all) struct SpawnResult {
  position : Array[Double]
  surface_y : Int32
}

///|
pub struct RaycastResult {
  block : @schema.BlockPos
  internal_id : @schema.InternalID
  distance : Double
  face : @geometry.FaceName
  click : (Float, Float, Float)
}

///|
/// An obstruction limits nearer contacts (e.g. melee) but isn't a target.
pub(all) enum BlockTrace {
  Clear
  Hit(RaycastResult)
  Obstructed(Double)
}

///|
pub fn BlockTrace::hit(self : BlockTrace) -> RaycastResult? {
  match self {
    Hit(hit) => Some(hit)
    _ => None
  }
}

///|
pub fn BlockTrace::obstruction(self : BlockTrace) -> Double? {
  match self {
    Clear => None
    Hit(hit) => Some(hit.distance)
    Obstructed(distance) => Some(distance)
  }
}

///|
fn clamp_click_offset(v : Double) -> Float {
  if v <= 0.0 {
    0.0
  } else if v >= 1.0 {
    1.0
  } else {
    Float::from_double(v)
  }
}

///|
pub fn find_surface_y(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  chunk_min_y : Int32,
  chunk_max_y : Int32,
  chunk_x : Int32,
  chunk_z : Int32,
  local_x : Int32,
  local_z : Int32,
) -> Int32? {
  for cy = chunk_max_y; cy >= chunk_min_y; {
    let key = chunk_key_by_chunk_xyz(chunk_x, cy, chunk_z)
    guard get_chunk_data(chunk_map, key) is Some(data) else { continue cy - 1 }
    for y = size - 1; y >= 0; {
      let idx = (y * size + local_z) * size + local_x
      if data[idx] != @schema.AIR_ID {
        return Some(cy * size + y)
      }
      continue y - 1
    } nobreak {
      continue cy - 1
    }
  } nobreak {
    None
  }
}

///|
pub fn raycast_blocks(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  origin : FixedArray[Double],
  dir : FixedArray[Double],
  max_dist : Double,
  air_id : UInt32,
  include_liquid_hit : Bool,
  clip_to_loaded? : World,
) -> BlockTrace {
  guard origin.length() >= 3 && dir.length() >= 3 && max_dist >= 0.0 else {
    Clear
  }
  let length = (dir[0] * dir[0] + dir[1] * dir[1] + dir[2] * dir[2]).sqrt()
  let eps = 0.00000001
  guard length >= eps else { Clear }
  let dx = dir[0] / length
  let dy = dir[1] / length
  let dz = dir[2] / length
  let direction = [dx, dy, dz]
  let mut bx = origin[0].floor().to_int()
  let mut by = origin[1].floor().to_int()
  let mut bz = origin[2].floor().to_int()
  let sx = if dx > 0.0 { 1 } else if dx < 0.0 { -1 } else { 0 }
  let sy = if dy > 0.0 { 1 } else if dy < 0.0 { -1 } else { 0 }
  let sz = if dz > 0.0 { 1 } else if dz < 0.0 { -1 } else { 0 }
  let inf = max_dist + 1.0
  let mut t_max_x = if sx == 0 {
    inf
  } else if sx > 0 {
    (bx.to_double() + 1.0 - origin[0]) / dx
  } else {
    (origin[0] - bx.to_double()) / -dx
  }
  let mut t_max_y = if sy == 0 {
    inf
  } else if sy > 0 {
    (by.to_double() + 1.0 - origin[1]) / dy
  } else {
    (origin[1] - by.to_double()) / -dy
  }
  let mut t_max_z = if sz == 0 {
    inf
  } else if sz > 0 {
    (bz.to_double() + 1.0 - origin[2]) / dz
  } else {
    (origin[2] - bz.to_double()) / -dz
  }
  let t_delta_x = if sx == 0 { inf } else { 1.0 / dx.abs() }
  let t_delta_y = if sy == 0 { inf } else { 1.0 / dy.abs() }
  let t_delta_z = if sz == 0 { inf } else { 1.0 / dz.abs() }
  let mut traveled = 0.0
  while traveled <= max_dist {
    let cell = get_block_id(chunk_map, size, bx, by, bz)
    // A diagonal column may be ready before the one crossed to reach it.
    // As with box hits, touching only a grid corner doesn't enter a cell.
    if cell is None && clip_to_loaded is Some(world) && world.contains_y(by) &&
      traveled < t_max_x && traveled < t_max_y && traveled < t_max_z {
      return Obstructed(traveled)
    }
    if cell is Some(id) &&
      id != air_id &&
      @block.lookup_by_internal_id(id) is Some(block) &&
      bounds_at(block, chunk_map, size, bx, by, bz).raycast_hit(
        Array::from_fixed_array(origin),
        direction,
        bx,
        by,
        bz,
        include_liquid_hit,
        max_dist~,
      )
      is Some(hit) {
      let click = (
        clamp_click_offset(origin[0] + dx * hit.distance - bx.to_double()),
        clamp_click_offset(origin[1] + dy * hit.distance - by.to_double()),
        clamp_click_offset(origin[2] + dz * hit.distance - bz.to_double()),
      )
      return Hit({
        block: @schema.BlockPos(bx, by, bz),
        internal_id: id,
        distance: hit.distance,
        face: hit.face,
        click,
      })
    }
    if t_max_x <= t_max_y && t_max_x <= t_max_z {
      bx = bx + sx
      traveled = t_max_x
      t_max_x = t_max_x + t_delta_x
    } else if t_max_y <= t_max_z {
      by = by + sy
      traveled = t_max_y
      t_max_y = t_max_y + t_delta_y
    } else {
      bz = bz + sz
      traveled = t_max_z
      t_max_z = t_max_z + t_delta_z
    }
  }
  Clear
}
