///|
let lava_source_id : UInt32 = @schema.decode_block_id(
  @block.lookup_by_name("lava").unwrap().internal_id(),
)

///|
const LAVA_SWELL = 0.16

///|
priv struct LavaDrop {
  chunks : @chunk.ChunkRuntime
  lead : Bool
  dx : Double
  dz : Double
}

///|
fn LavaDrop::exposed(self : LavaDrop, p : Particle) -> Bool {
  let chunks = self.chunks
  let x = p.x.floor().to_int()
  let y = p.y.floor().to_int()
  let z = p.z.floor().to_int()
  @level.is_lava_at(chunks.chunk_map, chunks.chunk_size, x, y, z) &&
  air_above(chunks, x, y, z)
}

///|
fn LavaDrop::write(
  self : LavaDrop,
  p : Particle,
  frame : FixedArray[Double],
  offset : Int32,
) -> Unit {
  // One cap splits into two drops. Both trajectories stay in its open column.
  let flight = (p.age - LAVA_SWELL).max(0.0)
  let u = flight / (p.lifetime - LAVA_SWELL)
  let swell = (p.age / LAVA_SWELL).min(1.0)
  frame[offset] = p.x + self.dx * u
  frame[offset + 1] = p.y +
    0.055 * swell * (1.0 - u) +
    7.5 * flight * (p.lifetime - p.age)
  frame[offset + 2] = p.z + self.dz * u
  let bubble = p.age < LAVA_SWELL
  frame[offset + 3] = if bubble {
    if self.lead {
      0.2 * swell
    } else {
      0.0
    }
  } else {
    p.size * (1.0 - u * u)
  }
  frame[offset + 4] = p.r * (1.0 - 0.38 * u * u)
  frame[offset + 5] = p.g * (0.55 + 0.45 * swell) * (1.0 - 0.9 * u)
  frame[offset + 6] = p.b * (1.0 - u) * (1.0 - u)
  frame[offset + 7] = if bubble { -2.0 } else { -1.0 }
}

///|
fn emit_lava_bubble(
  chunks : @chunk.ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Unit {
  let px = x.to_double() + 0.32 + 0.36 * heat_random.double()
  let py = y.to_double() + @genus.LIQUID_MAX_Y.to_double()
  let pz = z.to_double() + 0.32 + 0.36 * heat_random.double()
  let angle = heat_random.double() * 2.0 * @math.PI
  let (nx, nz) = (@math.cos(angle), @math.sin(angle))
  for lead in [true, false] {
    let travel = if lead { 0.17 } else { -0.24 }
    let flight = (if lead { 0.42 } else { 0.29 }) + 0.1 * heat_random.double()
    let drop : LavaDrop = { chunks, lead, dx: travel * nx, dz: travel * nz, }
    particles.emit(
      px,
      py,
      pz,
      Molten(drop),
      LAVA_SWELL + flight,
      if lead {
        0.095
      } else {
        0.065
      },
      0xffd04b,
    )
  }
}
