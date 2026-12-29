///|
const POUR_RIPPLE_TIME : Double = 0.38

///|
priv struct PourRipple {
  pos : @schema.BlockPos
  born : Double
}

///|
fn PourRipple::visible(
  self : PourRipple,
  chunks : @chunk.ChunkRuntime,
  time : Double,
) -> Bool {
  let pos = self.pos
  let map = chunks.chunk_map()
  let size = chunks.chunk_size
  time - self.born < POUR_RIPPLE_TIME &&
  @level.is_water_at(map, size, pos.x, pos.y, pos.z) &&
  !@level.is_water_at(map, size, pos.x, pos.y + 1, pos.z)
}

///|
fn PourRipple::write(
  self : PourRipple,
  frame : FixedArray[Double],
  index : Int32,
  time : Double,
) -> Unit {
  let t = (time - self.born) / POUR_RIPPLE_TIME
  write_water_ripple(
    frame,
    index,
    self.pos.x.to_double() + 0.5,
    self.pos.y.to_double() + @genus.LIQUID_MAX_Y.to_double(),
    self.pos.z.to_double() + 0.5,
    0.17 + 0.81 * t,
    0.9 * (1.0 - t),
  )
}

///|
fn GameRuntime::emit_bucket_particles(
  self : GameRuntime,
  change : @level.UseOnChange,
  hit : @level.RaycastResult,
) -> Unit {
  // The ray hits the liquid on pickup, but the supporting face on a pour.
  let pickup = change.id == @schema.AIR_ID
  let id = if pickup { hit.internal_id } else { change.id }
  guard @block.lookup_by_internal_id(id) is Some(block) else { return }
  let water = block.is_water()
  guard water || block.is_lava() else { return }
  let pos = change.position
  if water && !pickup {
    self.precipitation.ripples.push({ pos, born: self.precipitation.time, })
  }
  let x = pos.x.to_double()
  let y = pos.y.to_double() + @genus.LIQUID_MAX_Y.to_double()
  let z = pos.z.to_double()
  let (u, _, v) = hit.click
  let (count, speed, size) = if water {
    (12, 1.0, 0.035)
  } else {
    (7, 0.68, 0.058)
  }
  let gravity = if pickup { 4.0 } else { 16.0 }
  for i in 0..<count {
    let (nx, nz) = drop_direction(i, count)
    let radius = if pickup { 0.24 + 0.2 * water_random.double() } else { 0.09 }
    let (px, pz) = (x + 0.5 + nx * radius, z + 0.5 + nz * radius)
    let lift = speed * (1.8 + 1.35 * water_random.double())
    let (vx, vz, lifetime) = if pickup {
      let time = 0.19 + 0.08 * water_random.double()
      ((x + u.to_double() - px) / time, (z + v.to_double() - pz) / time, time)
    } else {
      let outward = speed * (0.75 + 0.9 * water_random.double())
      (nx * outward, nz * outward, 2.0 * lift / gravity)
    }
    let color = if water {
      water_drop_color(i)
    } else if i % 3 == 0 {
      0xffcf54
    } else {
      0xfa6418
    }
    emit_particle(
      px,
      y,
      pz,
      vx,
      lift,
      vz,
      gravity,
      lifetime,
      size + 0.032 * water_random.double(),
      color,
    )
  }
}
