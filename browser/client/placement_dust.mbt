///|
fn GameRuntime::emit_placement_dust(
  self : GameRuntime,
  added : @schema.InternalID,
  pos : @schema.BlockPos,
  face : @shape.FaceName,
  merged~ : Bool,
) -> Unit {
  guard @block.lookup_by_internal_id(added) is Some(block) else { return }
  let chunks = self.chunk_runtime
  let boxes = @level.bounds_at(block, chunks.chunk_map, chunks.chunk_size, pos.x, pos.y, pos.z)
    .collision_boxes()
  guard !boxes.is_empty() else { return }
  let sample = self.debris_sampler(block, pos.x, pos.z)
  let (axis, sign) = match face {
    PosX => (0, 1.0)
    NegX => (0, -1.0)
    PosY => (1, 1.0)
    NegY => (1, -1.0)
    PosZ => (2, 1.0)
    NegZ => (2, -1.0)
  }
  // One pair skims along the sides to clear the silhouette when viewed head-on.
  let skim_pair = debris_random.int(limit=2)
  for edge in 0..<4 {
    let bounds = boxes[edge % boxes.length()]
    let outward = (axis + 1 + edge / 2) % 3
    let side = if edge % 2 == 0 { -1.0 } else { 1.0 }
    let rim = if side > 0.0 {
      bounds.max[outward].to_double()
    } else {
      bounds.min[outward].to_double()
    }
    // Merged slabs fill the cell: the edge bordering the old half is buried.
    if merged && rim > 0.0 && rim < 1.0 {
      continue
    }
    let size = 0.028 + 0.022 * debris_random.double()
    let lifetime = 0.15 + 0.07 * debris_random.double()
    let gravity = 6.0
    fn component(i : Int32) -> (Double, Double) {
      let lo = bounds.min[i].to_double()
      let hi = bounds.max[i].to_double()
      if i == axis {
        let plane = if sign > 0.0 { lo } else { hi }
        let speed = if edge / 2 == skim_pair {
          1.2 * (hi - lo) / lifetime
        } else {
          gravity * lifetime * 0.5
        }
        (plane + sign * size * 0.5, sign * speed)
      } else if i == outward {
        (rim + side * size * 0.5, side * (0.65 + 0.55 * debris_random.double()))
      } else {
        (lo + (hi - lo) * debris_random.double(), 0.0)
      }
    }
    let (x, vx) = component(0)
    let (y, vy) = component(1)
    let (z, vz) = component(2)
    emit_particle(
      pos.x.to_double() + x,
      pos.y.to_double() + y,
      pos.z.to_double() + z,
      vx,
      vy,
      vz,
      gravity,
      lifetime,
      size,
      sample(),
    )
  }
}
