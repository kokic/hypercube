///|
const PARTICLE_LIMIT = 1024

///|
const PARTICLE_STRIDE = 8

///|
priv enum ParticleMotion {
  Ballistic(Double, Double, Double, Double)
  Molten(LavaDrop)
  Flutter(LeafDrift)
  Firefly(@chunk.ChunkRuntime, Double)
}

///|
priv struct Particle {
  x : Double
  y : Double
  z : Double
  motion : ParticleMotion
  lifetime : Double
  size : Double
  r : Double
  g : Double
  b : Double
  mut age : Double
}

///|
priv struct ParticleBatch {
  live : Array[Particle]
  mut frame : @ffi.Float32Array
  mut firefly_glow : Double
}

///|
let particles : ParticleBatch = {
  live: [],
  frame: @ffi.Float32Array::new(0),
  firefly_glow: 0.0,
}

///|
/// World units and seconds; positive gravity accelerates toward -Y.
pub fn emit_particle(
  x : Double,
  y : Double,
  z : Double,
  vx : Double,
  vy : Double,
  vz : Double,
  gravity : Double,
  lifetime : Double,
  size : Double,
  rgb : Int32,
) -> Unit {
  particles.emit(x, y, z, Ballistic(vx, vy, vz, gravity), lifetime, size, rgb)
}

///|
fn ParticleBatch::emit(
  self : ParticleBatch,
  x : Double,
  y : Double,
  z : Double,
  motion : ParticleMotion,
  lifetime : Double,
  size : Double,
  rgb : Int32,
) -> Unit {
  if self.live.length() >= PARTICLE_LIMIT || lifetime <= 0.0 || size <= 0.0 {
    return
  }
  self.live.push({
    x,
    y,
    z,
    motion,
    lifetime,
    size,
    r: ((rgb >> 16) & 0xff).to_double() / 255.0,
    g: ((rgb >> 8) & 0xff).to_double() / 255.0,
    b: (rgb & 0xff).to_double() / 255.0,
    age: 0.0,
  })
}

///|
/// In the blended rain pass, a negative opacity encodes a horizontal ripple.
/// Vertical streaks start at the lower endpoint, not the billboard center.
fn write_rain_instance(
  frame : FixedArray[Double],
  index : Int,
  x : Double,
  y : Double,
  z : Double,
  size : Double,
  opacity? : Double = 0.48,
  ripple? : Bool = false,
) -> Unit {
  let offset = index * PARTICLE_STRIDE
  frame[offset] = x
  frame[offset + 1] = y
  frame[offset + 2] = z
  frame[offset + 3] = size
  frame[offset + 4] = 0.63
  frame[offset + 5] = 0.78
  frame[offset + 6] = 1.0
  frame[offset + 7] = if ripple { -opacity } else { opacity }
}

///|
/// Borrowed until the next frame: world XYZ, diameter, normalized RGB,
/// leaf phase in radians (-1 for plain squares, -2 for a lava bubble).
pub fn particle_frame(delta : Double) -> @ffi.Float32Array {
  let live = particles.live
  if delta > 0.0 && !live.is_empty() {
    live.retain(p => {
      p.age += delta
      guard p.age < p.lifetime else { false }
      match p.motion {
        Ballistic(_, _, _, _) => true
        Molten(drop) => drop.exposed(p)
        Flutter(leaf) => leaf.in_air(p)
        Firefly(chunks, _) =>
          @level.get_block_id(
            chunks.chunk_map,
            chunks.chunk_size,
            p.x.floor().to_int(),
            p.y.floor().to_int(),
            p.z.floor().to_int(),
          ) ==
          Some(@schema.AIR_ID)
      }
    })
  }
  let length = live.length() * PARTICLE_STRIDE
  if particles.frame.length() != length {
    particles.frame = @ffi.Float32Array::new(length)
  }
  let frame = particles.frame.as_array()
  for i, p in live {
    let offset = i * PARTICLE_STRIDE
    let t = p.age
    let shrink = (4.0 * (p.lifetime - t) / p.lifetime).min(1.0)
    let glow = match p.motion {
      Ballistic(vx, vy, vz, gravity) => {
        frame[offset] = p.x + vx * t
        frame[offset + 1] = p.y + (vy - 0.5 * gravity * t) * t
        frame[offset + 2] = p.z + vz * t
        frame[offset + 7] = -1.0
        1.0
      }
      Molten(drop) => {
        drop.write(p, frame, offset)
        continue
      }
      Flutter(leaf) => {
        let (x, y, z, phase) = leaf.pose(p)
        frame[offset] = x
        frame[offset + 1] = y
        frame[offset + 2] = z
        frame[offset + 7] = phase
        1.0
      }
      Firefly(_, phase) => {
        frame[offset] = p.x + 0.31 * @math.sin(t + phase)
        frame[offset + 1] = p.y + 0.16 * @math.sin(1.7 * t + phase)
        frame[offset + 2] = p.z + 0.27 * @math.cos(0.8 * t + phase)
        frame[offset + 7] = -1.0
        particles.firefly_glow * (0.71 + 0.29 * @math.sin(3.7 * t + phase))
      }
    }
    frame[offset + 3] = p.size * shrink * glow
    frame[offset + 4] = p.r * glow
    frame[offset + 5] = p.g * glow
    frame[offset + 6] = p.b * glow
  }
  particles.frame
}

///|
pub fn clear_particles() -> Unit {
  particles.live.clear()
}
