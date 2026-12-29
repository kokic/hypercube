///|
const SNOW_RATE : Double = 208.0

///|
const SNOW_MELT : Double = 0.32

///|
priv struct Snowflake {
  x : Double
  z : Double
  hit : WeatherSurface
  born : Double
  arrival : Double
  expires : Double
  speed : Double
  size : Double
  phase : Double
  spin : Double
}

///|
fn PrecipitationBatch::spawn_snow(
  self : PrecipitationBatch,
  x : Double,
  player_y : Double,
  z : Double,
  hit : WeatherSurface,
) -> Unit {
  // Fade in at different heights so a moving player need not wait for snow
  // to fall from the top of the volume before seeing it at eye level.
  let y = player_y + 8.0 * self.random.double()
  guard y > hit.y else { return }
  let speed = 1.05 + 0.85 * self.random.double()
  let arrival = self.time + (y - hit.y) / speed
  let bottom = player_y - 8.0
  self.flakes.push({
    x,
    z,
    hit,
    born: self.time,
    arrival,
    expires: (arrival + SNOW_MELT).min(self.time + (y - bottom) / speed),
    speed,
    size: 0.065 + 0.06 * self.random.double(),
    phase: 2.0 * @math.PI * self.random.double(),
    spin: (if self.random.double() < 0.5 { -1.0 } else { 1.0 }) *
    (0.7 + 1.2 * self.random.double()),
  })
}

///|
fn Snowflake::write(
  self : Snowflake,
  frame : FixedArray[Double],
  index : Int32,
  time : Double,
  strength : Double,
) -> Unit {
  let age = time.min(self.arrival) - self.born
  let angle = self.phase + self.spin * age
  let sway = 0.95 * self.hit.sway.min(0.3)
  let fade = ((time - self.born) / SNOW_MELT)
    .min((self.expires - time) / SNOW_MELT)
    .min(1.0)
  let offset = index * PARTICLE_STRIDE
  frame[offset] = self.x + sway * @math.sin(angle)
  frame[offset + 1] = self.hit.y +
    self.size * 0.45 +
    self.speed * (self.arrival - time).max(0.0)
  frame[offset + 2] = self.z + sway * @math.cos(0.77 * angle)
  // In the blended pass, negative diameter selects a snowflake; its rotation
  // occupies the red channel because the ice tint is shared by all flakes.
  frame[offset + 3] = -self.size
  frame[offset + 4] = angle
  frame[offset + 5] = 0.0
  frame[offset + 6] = 0.0
  frame[offset + 7] = 0.94 * strength * fade
}
