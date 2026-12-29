///|
fn ParticleBatch::update_firefly_glow(
  self : ParticleBatch,
  sunlight : Sunlight,
) -> Unit {
  // Start during evening twilight, but finish fading by sunrise.
  let threshold = if sunlight.direction[0] < 0.0 { 0.8 } else { 0.4 }
  let glow = (1.0 - sunlight.daylight / threshold).max(0.0)
  if glow == 0.0 && self.firefly_glow > 0.0 {
    // A time command can jump straight to noon without advancing particle age.
    self.live.retain(p => !(p.motion is Firefly(_, _)))
  }
  self.firefly_glow = glow
}

///|
fn GameRuntime::emit_firefly(
  self : GameRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Unit {
  // Check the sampled air cell's column, not rendered light: glass roofs
  // transmit skylight and freshly edited chunks can still have stale light.
  let chunks = self.chunk_runtime
  let size = chunks.chunk_size
  let cell = @level.BlockAddress::new(size, x, y, z)
  for cy in cell.cy..<=chunks.chunk_max_y {
    let key = @level.chunk_key_by_chunk_xyz(cell.cx, cy, cell.cz)
    guard chunks.chunk_map.get(key) is Some(data) else { return }
    let start = if cy == cell.cy { cell.y + 1 } else { 0 }
    for row in start..<size {
      let id = data[@level.get_linear_block_index(cell.x, row, cell.z)]
      if id != @schema.AIR_ID {
        guard @block.lookup_by_internal_id(id) is Some(block) &&
          block.material is TintedLeaf else {
          return
        }
      }
    }
  }
  // Keep the entire drifting path inside the sampled air cell.
  particles.emit(
    x.to_double() + 0.5,
    y.to_double() + 0.25 + 0.5 * debris_random.double(),
    z.to_double() + 0.5,
    Firefly(chunks, 2.0 * @math.PI * debris_random.double()),
    2.8 + 1.6 * debris_random.double(),
    0.065 + 0.02 * debris_random.double(),
    0xe4ff7a,
  )
}
