///|
priv struct LeafDrift {
  chunks : @chunk.ChunkRuntime
  speed : Double
  phase : Double
}

///|
const LEAF_SWAY = 0.23

///|
const LEAF_MARGIN = 0.1

///|
fn LeafDrift::height(self : LeafDrift, p : Particle) -> Double {
  p.y - self.speed * p.age
}

///|
fn LeafDrift::pose(
  self : LeafDrift,
  p : Particle,
) -> (Double, Double, Double, Double) {
  let angle = self.phase + 3.2 * p.age
  (
    p.x + LEAF_SWAY * @math.sin(angle),
    self.height(p),
    p.z + 0.16 * @math.cos(0.75 * angle),
    angle,
  )
}

///|
fn LeafDrift::in_air(self : LeafDrift, p : Particle) -> Bool {
  // The billboard stays in its original column. Recheck only the cells it
  // touches, in case the player placed a block after the leaf detached.
  let x = p.x.floor().to_int()
  let z = p.z.floor().to_int()
  let y = self.height(p)
  let bottom = (y - LEAF_MARGIN).floor().to_int()
  let top = (y + LEAF_MARGIN).ceil().to_int()
  let chunks = self.chunks
  for row in bottom..<top {
    let id = @level.get_block_id(
      chunks.chunk_map(),
      chunks.chunk_size,
      x,
      row,
      z,
    )
    if id != Some(@schema.AIR_ID) {
      return false
    }
  }
  true
}

///|
fn GameRuntime::emit_vegetation_particles(
  self : GameRuntime,
  pos : FixedArray[Double],
  previous_tick : Int32,
  sunlight : Sunlight,
) -> Unit {
  particles.update_firefly_glow(sunlight)
  // Probe one column every five ticks, without catching up after a long frame.
  guard previous_tick / 5 != self.world.day_ticks().to_int() / 5 &&
    particles.live.length() < PARTICLE_LIMIT else {
    return
  }
  fn nearby(axis : Double) -> Int32 {
    let radius = 7
    axis.floor().to_int() + debris_random.int(limit=2 * radius + 1) - radius
  }
  let (x, z) = (nearby(pos[0]), nearby(pos[2]))
  let foot = pos[1].floor().to_int()
  let chunks = self.chunk_runtime
  for height in 0..<=8 {
    let y = foot + height
    guard @level.get_block_id(chunks.chunk_map(), chunks.chunk_size, x, y, z)
      is Some(id) else {
      return
    }
    if id == @schema.AIR_ID {
      continue
    }
    guard height > 0 &&
      @block.lookup_by_internal_id(id) is Some(block) &&
      block.material is TintedLeaf else {
      return
    }
    if particles.firefly_glow > 0.0 {
      self.emit_firefly(x, y - 1, z)
    }
    return self.emit_falling_leaf(block, x, y, z, height)
  }
  guard particles.firefly_glow > 0.0 else { return }
  for depth in 1..<=3 {
    let y = foot - depth
    guard @level.get_block_id(chunks.chunk_map, chunks.chunk_size, x, y, z)
      is Some(id) else {
      return
    }
    if id == @schema.AIR_ID {
      continue
    }
    if @block.lookup_by_internal_id(id) is Some(block) &&
      (
        block.name is ("grass" | "pre-classic.grass") ||
        block.material is TintedLeaf
      ) {
      self.emit_firefly(x, y + 1, z)
    }
    return
  }
}

///|
fn GameRuntime::emit_falling_leaf(
  self : GameRuntime,
  block : @block.Block,
  x : Int32,
  y : Int32,
  z : Int32,
  height : Int32,
) -> Unit {
  guard block.faces.neg_y is Some(name) &&
    self.debris_palettes.get(name) is Some(colors) else {
    return
  }
  let shade = self.debris_shader(block, x, z)
  let drift : LeafDrift = {
    chunks: self.chunk_runtime,
    speed: 0.65 + 0.35 * debris_random.double(),
    phase: 2.0 * @math.PI * debris_random.double(),
  }
  fn center(cell : Int32) -> Double {
    let margin = LEAF_SWAY + LEAF_MARGIN
    cell.to_double() + margin + (1.0 - 2.0 * margin) * debris_random.double()
  }
  particles.emit(
    center(x),
    y.to_double() - LEAF_MARGIN,
    center(z),
    Flutter(drift),
    ((height.to_double() - 2.0 * LEAF_MARGIN) / drift.speed).min(5.0),
    0.085 + 0.045 * debris_random.double(),
    shade(colors[debris_random.int(limit=colors.length())]),
  )
}
