///|
/// A single solar sample drives the sky palette, terrain and entity lighting.
pub struct Sunlight {
  direction : FixedArray[Double]
  daylight : Double
  intensity : Float
}

///|
fn Sunlight::at(ticks : Double) -> Sunlight {
  let angle = ticks / @level.DAY_TICKS.to_double() * 2.0 * @math.PI
  let elevation = @math.sin(angle)
  let t = ((elevation + 0.25) / 0.55).clamp(min=0.0, max=1.0)
  let daylight = t * t * (3.0 - 2.0 * t)
  {
    direction: [@math.cos(angle), elevation, 0.0],
    daylight,
    intensity: Float::from_double(0.42 + 0.58 * daylight),
  }
}
