///|
/// A day starts at sunrise; noon, sunset and midnight follow at quarter turns.
pub const DAY_TICKS : Int32 = 24000

///|
pub const NIGHT_START : Int32 = DAY_TICKS * 13 / 24

///|
pub const TICKS_PER_SECOND : Int32 = 20

///|
/// Wrap on a day boundary after 2^24 days (over 600 years of play), while
/// Double still represents frame increments to within 1/16384 of a tick.
const CLOCK_DAYS : Int32 = 1 << 24

///|
let clock_period : Double = CLOCK_DAYS.to_double() * DAY_TICKS.to_double()

///|
#derive(Debug)
pub struct ClockSnapshot {
  day_ticks : Double
  elapsed_days : Int32
}

///|
pub extend ClockSnapshot with Debug::{to_repr}

///|
pub fn ClockSnapshot::parse(
  day_ticks : Double,
  elapsed_days : Int32,
) -> ClockSnapshot? {
  guard day_ticks >= 0.0 && day_ticks < DAY_TICKS.to_double() &&
    elapsed_days >= 0 && elapsed_days < CLOCK_DAYS else {
    None
  }
  Some({ day_ticks, elapsed_days, })
}

///|
pub fn World::clock_snapshot(self : World) -> ClockSnapshot {
  let day_ticks = self.day_ticks()
  let sunrise = self.clock_ticks - day_ticks
  { day_ticks, elapsed_days: (sunrise / DAY_TICKS.to_double()).to_int(), }
}

///|
pub fn World::restore_clock(self : World, clock : ClockSnapshot) -> Unit {
  let sunrise = clock.elapsed_days.to_double() * DAY_TICKS.to_double()
  // Adding a fraction just before the last sunrise can round up to the period.
  self.clock_ticks = (sunrise + clock.day_ticks) % clock_period
}

///|
fn World::elapsed_ticks(self : World) -> Double {
  self.clock_ticks
}

///|
pub fn World::day_ticks(self : World) -> Double {
  self.clock_ticks % DAY_TICKS.to_double()
}

///|
fn wrap_ticks(ticks : Double, period : Double) -> Double {
  let remainder = ticks % period
  if remainder < 0.0 { (remainder + period) % period } else { remainder }
}

///|
pub fn World::set_day_ticks(self : World, ticks : Int32) -> Unit {
  let sunrise = self.clock_ticks - self.day_ticks()
  self.clock_ticks = sunrise + wrap_ticks(ticks.to_double(), DAY_TICKS.to_double())
}

///|
pub fn World::add_ticks(self : World, ticks : Double) -> Unit {
  let elapsed = self.clock_ticks + ticks
  guard elapsed.is_finite() else { return }
  self.clock_ticks = wrap_ticks(elapsed, clock_period)
}

///|
/// Like a clock command, rest skips to sunrise without simulating the gap.
pub fn World::skip_night(self : World) -> Bool {
  let now = self.day_ticks()
  guard now >= NIGHT_START.to_double() else { false }
  self.add_ticks(DAY_TICKS.to_double() - now)
  true
}

///|
/// Advance by simulation seconds, preserving partial ticks between frames.
pub fn World::advance_time(self : World, delta : Double) -> Unit {
  if delta > 0.0 {
    self.add_ticks(delta * TICKS_PER_SECOND.to_double())
  }
}
