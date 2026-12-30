///|
#derive(Eq)
pub(all) enum Weather {
  Clear
  Rain
  Snow
}

///|
priv enum WeatherMode {
  Natural(LocalWeather?)
  Manual(Weather)
}

///|
priv struct LocalWeather {
  pos : @schema.BlockPos
  sampled : Weather
  since : Double
  previous : Weather
  mut last_tick : Double
}

///|
pub fn World::set_weather(self : World, weather : Weather) -> Unit {
  self.weather_mode = Manual(weather)
}

///|
pub fn World::use_natural_weather(self : World) -> Unit {
  self.weather_mode = Natural(None)
}

///|
pub fn World::is_natural_weather(self : World) -> Bool {
  self.weather_mode is Natural(_)
}

///|
const WEATHER_PERIOD : Int32 = 310 * TICKS_PER_SECOND

///|
/// Align a full period with new-world noon, without wrapping at sunrise.
/// Each period has one wet spell, with at least 150 seconds dry between spells.
fn World::in_wet_spell(self : World, ticks : Double) -> Bool {
  let shifted = ticks + (WEATHER_PERIOD - DAY_TICKS / 4).to_double()
  let period = WEATHER_PERIOD.to_double()
  let index = (shifted / period).floor().to_uint()
  let roll = salted_seed(self.seed, (index + 1U) * 0x9e3779b9U)
  let start = 60 + (roll & 0xffffU).reinterpret_as_int() % 51
  let duration = 75 + (roll >> 16).reinterpret_as_int() % 36
  let seconds = shifted % period / TICKS_PER_SECOND.to_double()
  seconds >= start.to_double() && seconds < (start + duration).to_double()
}

///|
const WEATHER_SETTLE_TICKS : Int32 = TICKS_PER_SECOND * 3 / 4

///|
fn LocalWeather::visible(self : LocalWeather) -> Weather {
  if self.last_tick - self.since >= WEATHER_SETTLE_TICKS.to_double() {
    self.sampled
  } else {
    self.previous
  }
}

///|
/// Only continuous player movement needs smoothing. A time jump or teleport
/// starts a fresh observation, just like entering a new wet spell.
pub fn World::weather_at(
  self : World,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Weather {
  let cache = match self.weather_mode {
    Manual(weather) => return weather
    Natural(cache) => cache
  }
  let now = self.elapsed_ticks()
  guard self.kind is (Infinite | Finite) && self.in_wet_spell(now) else {
    if cache is Some(_) {
      self.weather_mode = Natural(None)
    }
    return Clear
  }
  let nearby = if cache is Some(last) &&
    now >= last.last_tick &&
    now - last.last_tick < WEATHER_SETTLE_TICKS.to_double() &&
    (wx - last.pos.x).abs() <= 8 &&
    (wy - last.pos.y).abs() <= 8 &&
    (wz - last.pos.z).abs() <= 8 {
    if wx == last.pos.x && wy == last.pos.y && wz == last.pos.z {
      last.last_tick = now
      return last.visible()
    }
    Some(last)
  } else {
    None
  }
  let sampled = self.local_precipitation(wx, wy, wz)
  let next : LocalWeather = {
    pos: @schema.BlockPos(wx, wy, wz),
    sampled,
    since: if nearby is Some(last) && sampled == last.sampled {
      last.since
    } else {
      now
    },
    previous: match nearby {
      Some(last) => last.visible()
      None => sampled
    },
    last_tick: now,
  }
  self.weather_mode = Natural(Some(next))
  next.visible()
}
