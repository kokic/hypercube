///|
/// A day starts at sunrise; noon, sunset and midnight follow at quarter turns.
pub const DAY_TICKS : Int32 = 24000

///|
pub const NIGHT_START : Int32 = DAY_TICKS * 13 / 24

///|
pub const TICKS_PER_SECOND : Int32 = 20

///|
pub fn World::day_ticks(self : World) -> Double {
  self.day_ticks
}

///|
pub fn World::set_day_ticks(self : World, ticks : Double) -> Unit {
  if ticks.is_finite() {
    let period = DAY_TICKS.to_double()
    let remainder = ticks % period
    self.day_ticks = if remainder < 0.0 {
      (remainder + period) % period
    } else {
      remainder
    }
  }
}

///|
/// Like a clock command, rest skips to sunrise without simulating the gap.
pub fn World::skip_night(self : World) -> Bool {
  guard self.day_ticks >= NIGHT_START.to_double() else { false }
  self.set_day_ticks(DAY_TICKS.to_double())
  true
}

///|
/// Advance by simulation seconds, preserving partial ticks between frames.
pub fn World::advance_time(self : World, delta : Double) -> Unit {
  if delta > 0.0 {
    self.set_day_ticks(self.day_ticks + delta * TICKS_PER_SECOND.to_double())
  }
}
