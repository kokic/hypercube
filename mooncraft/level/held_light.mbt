///|
#derive(Eq)
pub(all) struct HeldLightSource {
  pos : @schema.BlockPos
  intensity : Int32
}

///|
/// A new volume signals an upload. Its YZX bytes are borrowed until the next solve.
pub struct HeldLightVolume {
  origin : @schema.BlockPos
  size : Int32
  levels : FixedArray[Byte]
}

///|
const HELD_LIGHT_RADIUS : Int32 = MAX_LIGHT - 1

///|
const HELD_LIGHT_SIZE : Int32 = 2 * HELD_LIGHT_RADIUS + 1

///|
struct HeldLightSolver {
  opacity : FixedArray[Byte]
  levels : FixedArray[Byte]
  queue : Array[Int32]
}

///|
pub fn HeldLightSolver::new() -> HeldLightSolver {
  let cells = HELD_LIGHT_SIZE * HELD_LIGHT_SIZE * HELD_LIGHT_SIZE
  {
    opacity: FixedArray::make(cells, 0),
    levels: FixedArray::make(cells, 0),
    queue: [],
  }
}

///|
/// Each step costs at least one, so only copy row spans inside the source's
/// Manhattan radius. Missing columns and rows outside the world stay opaque.
fn HeldLightSolver::copy_opacity(
  self : HeldLightSolver,
  cache : LightCache,
  world : World,
  source : HeldLightSource,
  origin : @schema.BlockPos,
) -> Unit {
  let { x, y, z } = source.pos
  let radius = source.intensity - 1
  let size = cache.size
  let cx_min = @util.floor_div(x - radius, size)
  let cx_max = @util.floor_div(x + radius, size)
  let cz_min = @util.floor_div(z - radius, size)
  let cz_max = @util.floor_div(z + radius, size)
  let y_min = world.min_y()
  let y_max = world.max_y()
  self.opacity.fill(MAX_LIGHT.to_byte())
  for cz in cz_min..<=cz_max {
    let z0 = cz * size
    for cx in cx_min..<=cx_max {
      guard cache.columns.get(chunk_column_key_by_chunk_xz(cx, cz))
        is Some(column) else {
        continue
      }
      let x0 = cx * size
      for wz in (z - radius).max(z0)..<=(z + radius).min(z0 + size - 1) {
        let reach = radius - (wz - z).abs()
        for wy in y_min.max(y - reach)..<=y_max.min(y + reach) {
          let dx = reach - (wy - y).abs()
          let left = x0.max(x - dx)
          let right = (x0 + size - 1).min(x + dx)
          guard left <= right else { continue }
          let row = (wy - cache.min_cy * size) * size + (wz - z0)
          let dest = (wy - origin.y) * HELD_LIGHT_SIZE + (wz - origin.z)
          column.opacity.blit_to(
            self.opacity,
            src_offset=row * size + (left - x0),
            dst_offset=dest * HELD_LIGHT_SIZE + (left - origin.x),
            len=right - left + 1,
          )
        }
      }
    }
  }
}

///|
pub fn HeldLightSolver::solve(
  self : HeldLightSolver,
  cache : LightCache,
  world : World,
  source : HeldLightSource,
) -> HeldLightVolume? {
  let { x, y, z } = source.pos
  guard source.intensity > 0 && source.intensity <= MAX_LIGHT &&
    world.contains_y(y) else { None }
  let origin = @schema.BlockPos(
    x - HELD_LIGHT_RADIUS,
    y - HELD_LIGHT_RADIUS,
    z - HELD_LIGHT_RADIUS,
  )
  self.copy_opacity(cache, world, source, origin)
  let center = self.levels.length() / 2
  guard self.opacity[center].to_int() < MAX_LIGHT else { None }
  self.levels.fill(0)
  self.levels[center] = source.intensity.to_byte()
  self.queue.clear()
  self.queue.push(center)
  for head = 0; head < self.queue.length(); head = head + 1 {
    spread_light(
      HELD_LIGHT_SIZE, HELD_LIGHT_SIZE, self.opacity, self.levels, self.queue,
      self.queue[head], skylight=false,
    )
  }
  Some({ origin, size: HELD_LIGHT_SIZE, levels: self.levels })
}
