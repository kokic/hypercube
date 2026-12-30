///|
/// A blocked or unloaded source is a cached result too. Only its own cell
/// can unblock it, whereas a lit source depends on every reachable cell.
priv struct HeldLightSample {
  source : @level.HeldLightSource
  volume : @level.HeldLightVolume?
}

///|
fn HeldLightSample::radius(self : HeldLightSample) -> Int32 {
  if self.volume is Some(_) { self.source.intensity - 1 } else { 0 }
}

///|
pub fn ChunkRuntime::update_held_light(
  self : ChunkRuntime,
  source : @level.HeldLightSource?,
) -> @level.HeldLightVolume? {
  let lighting = self.lighting
  guard source is Some(lamp) else {
    lighting.held_light = None
    return None
  }
  if lighting.held_light is Some(sample) && sample.source == lamp {
    return sample.volume
  }
  let volume = lighting.held_solver.solve(lighting.light_cache, self.world, lamp)
  lighting.held_light = Some({ source: lamp, volume })
  volume
}

///|
pub fn ChunkRuntime::held_light_at(
  self : ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Int32 {
  guard self.lighting.held_light is Some({ volume: Some(light), .. }) else { 0 }
  let dx = x - light.origin.x
  let dy = y - light.origin.y
  let dz = z - light.origin.z
  let size = light.size
  guard dx >= 0 && dx < size && dy >= 0 && dy < size && dz >= 0 && dz < size else {
    0
  }
  light.levels[(dy * size + dz) * size + dx].to_int()
}

///|
fn ChunkRuntime::invalidate_held_light_column(
  self : ChunkRuntime,
  cx : Int32,
  cz : Int32,
) -> Unit {
  guard self.lighting.held_light is Some(sample) else { return }
  let pos = sample.source.pos
  let size = self.chunk_size
  fn distance(coord : Int32, column : Int32) -> Int32 {
    let start = column * size
    (coord - coord.clamp(min=start, max=start + size - 1)).abs()
  }
  if distance(pos.x, cx) + distance(pos.z, cz) <= sample.radius() {
    self.lighting.held_light = None
  }
}

///|
fn ChunkRuntime::update_block_light(
  self : ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
  id : UInt32,
) -> Bool {
  guard self.lighting.light_cache.update_block(self.chunk_map, x, y, z, id) else {
    false
  }
  if self.lighting.held_light is Some(sample) {
    let pos = sample.source.pos
    if (pos.x - x).abs() + (pos.y - y).abs() + (pos.z - z).abs() <= sample.radius() {
      self.lighting.held_light = None
    }
  }
  true
}
