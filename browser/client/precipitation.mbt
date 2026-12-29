///|
const PRECIPITATION_RADIUS : Double = 10.0

///|
priv struct PrecipitationBatch {
  drops : Array[RainDrop]
  flakes : Array[Snowflake]
  ripples : Array[PourRipple]
  random : @random.Rand
  mut time : Double
  mut snow_strength : Double
  mut edit_revision : Int32
  mut frame : @ffi.Float32Array
}

///|
fn PrecipitationBatch::new() -> PrecipitationBatch {
  {
    drops: [],
    flakes: [],
    ripples: [],
    random: @util.random_time_based(),
    time: 0.0,
    snow_strength: 0.0,
    edit_revision: 0,
    frame: @ffi.Float32Array::new(0),
  }
}

///|
fn PrecipitationBatch::tick(
  self : PrecipitationBatch,
  chunks : @chunk.ChunkRuntime,
  position : FixedArray[Double],
  delta : Double,
) -> @ffi.Float32Array {
  let weather = chunks.world.weather()
  guard delta > 0.0 else { return self.frame }
  if weather is Clear &&
    self.drops.is_empty() &&
    self.flakes.is_empty() &&
    self.ripples.is_empty() {
    self.snow_strength = 0.0
    return self.frame
  }
  let previous = self.time
  self.time += delta
  self.ripples.retain(ripple => ripple.visible(chunks, self.time))
  let edited = self.edit_revision != chunks.edit_revision
  self.edit_revision = chunks.edit_revision
  self.drops.retain(drop => {
    self.time < drop.expires &&
    (!edited || weather_surface(chunks, drop.x, drop.z) == Some(drop.hit))
  })
  self.snow_strength = if weather is Snow {
    (self.snow_strength + 2.0 * delta).min(1.0)
  } else {
    (self.snow_strength - 1.25 * delta).max(0.0)
  }
  self.flakes.retain(flake => {
    // Snow can outlive its loaded column after flying or teleporting away.
    let dx = flake.x - position[0]
    let dz = flake.z - position[2]
    self.snow_strength > 0.0 &&
    self.time < flake.expires &&
    dx * dx + dz * dz <= 4.0 * PRECIPITATION_RADIUS * PRECIPITATION_RADIUS &&
    (!edited || weather_surface(chunks, flake.x, flake.z) == Some(flake.hit))
  })
  let rate = match weather {
    Clear => return self.pack()
    Rain => RAIN_RATE
    Snow => SNOW_RATE
  }
  let count = ((self.time * rate).floor() - (previous * rate).floor()).to_int()
  for _ in 0..<count.min(48) {
    if weather is Snow &&
      self.flakes.length() + self.drops.length() + self.ripples.length() >=
      PARTICLE_LIMIT {
      break
    }
    let dx = PRECIPITATION_RADIUS * (2.0 * self.random.double() - 1.0)
    let dz = PRECIPITATION_RADIUS * (2.0 * self.random.double() - 1.0)
    guard dx * dx + dz * dz <= PRECIPITATION_RADIUS * PRECIPITATION_RADIUS else {
      continue
    }
    let (x, z) = (position[0] + dx, position[2] + dz)
    guard weather_surface(chunks, x, z) is Some(hit) else { continue }
    if weather is Snow {
      self.spawn_snow(x, position[1], z, hit)
    } else {
      self.spawn_rain(x, position[1], z, hit, delta)
    }
  }
  self.pack()
}

///|
fn PrecipitationBatch::pack(self : PrecipitationBatch) -> @ffi.Float32Array {
  let rain_count = self.drops.fold(init=0, (n, drop) => {
    if self.time >= drop.arrival && !drop.hit.water {
      n + 2
    } else {
      n + 1
    }
  })
  // Leave room for both halves of a rain impact during a transition.
  let snow_start = rain_count + self.ripples.length()
  self.flakes.truncate((PARTICLE_LIMIT - snow_start).max(0))
  let size = (snow_start + self.flakes.length()) * PARTICLE_STRIDE
  if self.frame.length() != size {
    self.frame = @ffi.Float32Array::new(size)
  }
  let frame = self.frame.as_array()
  self.pack_rain(frame)
  for i, ripple in self.ripples {
    ripple.write(frame, rain_count + i, self.time)
  }
  for i, flake in self.flakes {
    flake.write(frame, snow_start + i, self.time, self.snow_strength)
  }
  self.frame
}
