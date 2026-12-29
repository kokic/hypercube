///|
const TORCH_SOURCE_LIMIT = 16

///|
let heat_random : @random.Rand = @util.random_time_based()

///|
let flame_torch_id : UInt32 = @schema.decode_block_id(
  @block.lookup_by_name("torch").unwrap().internal_id(),
)

///|
fn air_above(
  chunks : @chunk.ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  @level.get_block_id(chunks.chunk_map, chunks.chunk_size, x, y + 1, z) ==
  Some(@schema.AIR_ID)
}

///|
fn emit_torch_flame(
  chunks : @chunk.ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
  state : UInt32,
) -> Unit {
  let transform = @genus.TorchTransform::from(state.reinterpret_as_int())
  let (tx, ty, tz) = transform.apply((0.5, @genus.torch_top, 0.5), 0, 0, 0)
  let px = x.to_double() + tx.to_double()
  let py = y.to_double() + ty.to_double()
  let pz = z.to_double() + tz.to_double()
  let open = air_above(chunks, x, y, z)
  let heat = heat_random.double()
  let lifetime = if open { 0.28 + 0.22 * heat } else { 0.2 }
  let color = if heat > 0.6 { 0xffdf71 } else { 0xff862c }
  emit_particle(
    px,
    py,
    pz,
    (heat_random.double() - 0.5) * 0.36,
    0.55 + 0.36 * heat,
    (heat_random.double() - 0.5) * 0.36,
    0.8,
    lifetime,
    0.045 + 0.038 * heat_random.double(),
    color,
  )
  if open && heat_random.double() < 0.18 {
    emit_particle(
      px,
      py + 0.12,
      pz,
      (heat_random.double() - 0.5) * 0.28,
      0.48,
      (heat_random.double() - 0.5) * 0.28,
      -0.16,
      0.75 + 0.35 * heat_random.double(),
      0.065 + 0.035 * heat_random.double(),
      0x857b74,
    )
  }
}

///|
fn GameRuntime::emit_heat_particles(
  self : GameRuntime,
  position : FixedArray[Double],
  previous_tick : Int32,
) -> Unit {
  let tick = self.world.day_ticks().to_int()
  guard previous_tick / 3 != tick / 3 &&
    particles.live.length() < PARTICLE_LIMIT else {
    return
  }
  let chunks = self.chunk_runtime
  let size = chunks.chunk_size
  let px = position[0].floor().to_int()
  let py = position[1].floor().to_int()
  let pz = position[2].floor().to_int()
  let lo = @level.BlockAddress::new(size, px - 6, py - 3, pz - 6)
  let hi = @level.BlockAddress::new(size, px + 6, py + 5, pz + 6)
  let torches : Array[(Int32, Int32, Int32, UInt32)] = []
  let lava : Array[(Int32, Int32, Int32)] = []
  // Even a lake produces at most one burst every other pass.
  let sample_lava = previous_tick / 6 != tick / 6
  // Clip the search to the intersection with each loaded chunk.
  fn collect(cx : Int32, cy : Int32, cz : Int32) -> Unit {
    let key = @level.chunk_key_by_chunk_xyz(cx, cy, cz)
    guard chunks.chunk_map.get(key) is Some(data) else { return }
    let x0 = if cx == lo.cx { lo.x } else { 0 }
    let x1 = if cx == hi.cx { hi.x } else { size - 1 }
    let y0 = if cy == lo.cy { lo.y } else { 0 }
    let y1 = if cy == hi.cy { hi.y } else { size - 1 }
    let z0 = if cz == lo.cz { lo.z } else { 0 }
    let z1 = if cz == hi.cz { hi.z } else { size - 1 }
    for y in y0..<=y1 {
      for z in z0..<=z1 {
        let row = @level.get_linear_block_index(0, y, z)
        for x in x0..<=x1 {
          let id = data[row + x]
          let kind = @schema.decode_block_id(id)
          if kind == flame_torch_id {
            let state = @schema.decode_state(id)
            torches.push((cx * size + x, cy * size + y, cz * size + z, state))
          } else if sample_lava &&
            kind == lava_source_id &&
            heat_random.int(limit=4) == 0 {
            let (wx, wy, wz) = (cx * size + x, cy * size + y, cz * size + z)
            if air_above(chunks, wx, wy, wz) {
              lava.push((wx, wy, wz))
            }
          }
        }
      }
    }
  }
  for cy in lo.cy..<=hi.cy {
    for cz in lo.cz..<=hi.cz {
      for cx in lo.cx..<=hi.cx {
        collect(cx, cy, cz)
      }
    }
  }
  // A dense build must not always starve torches later in chunk order.
  if torches.length() > TORCH_SOURCE_LIMIT {
    torches.shuffle_in_place(rand=limit => heat_random.int(limit~))
  }
  for i in 0..<torches.length().min(TORCH_SOURCE_LIMIT) {
    let (x, y, z, state) = torches[i]
    emit_torch_flame(chunks, x, y, z, state)
    if particles.live.length() >= PARTICLE_LIMIT {
      break
    }
  }
  // Leave the last quarter of the batch available for interaction effects.
  if !lava.is_empty() && particles.live.length() + 2 <= PARTICLE_LIMIT * 3 / 4 {
    let (x, y, z) = lava[heat_random.int(limit=lava.length())]
    emit_lava_bubble(chunks, x, y, z)
  }
}
