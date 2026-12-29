///|
const RAIN_SPEED : Double = 18.0

///|
const RAIN_RATE : Double = 960.0

///|
const SPLASH_TIME : Double = 0.21

///|
priv struct RainDrop {
  x : Double
  z : Double
  hit : WeatherSurface
  arrival : Double
  expires : Double
  length : Double
  splash_angle : Double
}

///|
fn PrecipitationBatch::spawn_rain(
  self : PrecipitationBatch,
  x : Double,
  player_y : Double,
  z : Double,
  hit : WeatherSurface,
  delta : Double,
) -> Unit {
  let bottom = player_y - 8.0
  // Stagger births within the frame to avoid horizontal bands at low FPS.
  let start = player_y + 8.0 + 2.0 * self.random.double()
  let y = start - RAIN_SPEED * delta * self.random.double()
  guard y > hit.y.max(bottom) else { return }
  let arrival = self.time + (y - hit.y) / RAIN_SPEED
  // Drops over deep valleys leave the local volume without splashing.
  let expires = if hit.y < bottom {
    self.time + (y - bottom) / RAIN_SPEED
  } else if self.random.double() < 0.22 {
    arrival + SPLASH_TIME
  } else {
    arrival
  }
  self.drops.push({
    x,
    z,
    hit,
    arrival,
    expires,
    length: 0.35 + 0.34 * self.random.double(),
    splash_angle: @math.PI * self.random.double(),
  })
}

///|
fn write_water_ripple(
  frame : FixedArray[Double],
  index : Int32,
  x : Double,
  surface : Double,
  z : Double,
  diameter : Double,
  opacity : Double,
) -> Unit {
  write_rain_instance(
    frame,
    index,
    x,
    surface + 0.012,
    z,
    diameter,
    opacity~,
    ripple=true,
  )
}

///|
fn PrecipitationBatch::pack_rain(
  self : PrecipitationBatch,
  frame : FixedArray[Double],
) -> Unit {
  for i = 0, index = 0; i < self.drops.length(); {
    let drop = self.drops[i]
    let age = self.time - drop.arrival
    if age < 0.0 {
      let y = drop.hit.y - RAIN_SPEED * age
      write_rain_instance(frame, index, drop.x, y, drop.z, drop.length)
      continue i + 1, index + 1
    }
    let t = age / SPLASH_TIME
    let alpha = 0.9 * (1.0 - t)
    if drop.hit.water {
      write_water_ripple(
        frame,
        index,
        drop.x,
        drop.hit.y,
        drop.z,
        0.07 + 0.35 * t,
        alpha,
      )
      continue i + 1, index + 1
    }
    let dx = 0.16 * t * @math.cos(drop.splash_angle)
    let dz = 0.16 * t * @math.sin(drop.splash_angle)
    let y = drop.hit.y + 0.39 * t * (1.0 - t)
    write_rain_instance(
      frame,
      index,
      drop.x + dx,
      y,
      drop.z + dz,
      0.045,
      opacity=alpha,
    )
    write_rain_instance(
      frame,
      index + 1,
      drop.x - dx,
      y,
      drop.z - dz,
      0.045,
      opacity=alpha,
    )
    continue i + 1, index + 2
  }
}
