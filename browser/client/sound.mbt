///|
// Each recipe is a stable cache key. Only the audio host knows the sample rate
// and whether a first playback actually needs samples.
pub struct Sound {
  synthesize : (Int32) -> @ffi.Float32Array
  stereo : StereoPan?
}

///|
pub struct StereoPan {
  pan : Double
}

///|
priv struct Timbre {
  body_hz : Double
  edge_hz : Double
  grit : Double
}

///|
priv struct Strike {
  delay_ms : Double
  pressure : Double
  noise : Double
}

///|
fn Timbre::strike(
  self : Timbre,
  samples : FixedArray[Double],
  rate : Double,
  strike : Strike,
  attack_ms : Double,
) -> Unit {
  let first = (strike.delay_ms * rate / 1000.0).to_int()
  let body = 1.0 - @math.exp(-2.0 * @math.PI * self.body_hz / rate)
  let edge = 1.0 - @math.exp(-2.0 * @math.PI * self.edge_hz / rate)
  let seed = 0x4ab375d1U + first.reinterpret_as_uint()
  for i = first, state = seed, low = 0.0, high = 0.0; i < samples.length(); {
    let a = state ^ (state << 13)
    let b = a ^ (a >> 17)
    let next = b ^ (b << 5)
    let white = next.reinterpret_as_int().to_double() / 2147483648.0
    let upper = high + edge * (white - high)
    let lower = low + body * (upper - low)
    let texture = lower + self.grit * (upper - lower)
    let t = (i - first).to_double() / rate
    // One bipolar pressure transient with zero integral, not a pitched oscillator.
    let u = (t * self.body_hz * 0.5).min(1.0)
    let pulse = u * (2.0 - 5.0 * u) * (1.0 - u) * (1.0 - u)
    let rise = (t * 1000.0 / attack_ms).min(1.0)
    let tail = (samples.length() - 1 - i).to_double() /
      (samples.length() - first).to_double()
    let rustle = strike.noise * texture * rise * tail * tail
    samples[i] += strike.pressure * pulse + rustle
    continue i + 1, next, lower, upper
  }
}

///|
fn Timbre::sound(
  self : Timbre,
  duration_ms : Double,
  peak : Double,
  strikes : ReadOnlyArray[Strike],
  attack_ms~ : Double = 2.0,
) -> Sound {
  let synthesize = (sample_rate : Int32) => {
    let rate = sample_rate.to_double()
    let buffer = @ffi.Float32Array::new((duration_ms * rate / 1000.0).to_int())
    let samples = buffer.as_array()
    for strike in strikes {
      self.strike(samples, rate, strike, attack_ms)
    }
    let gain = peak / samples.fold(init=0.0, (m, x) => m.max(x.abs()))
    for i, sample in samples {
      samples[i] = sample * gain
    }
    buffer
  }
  { synthesize, stereo: None, }
}

///|
priv enum ContactAction {
  Step
  Fracture
  Place
}

///|
priv struct ContactSounds {
  step : Sound
  fracture : Sound
  place : Sound
}

///|
fn Timbre::contacts(self : Timbre) -> ContactSounds {
  {
    step: self.sound(112.0, 0.095, [
      { delay_ms: 0.0, pressure: 1.0, noise: 0.45 },
      { delay_ms: 29.0, pressure: 0.2, noise: 0.4 },
    ]),
    fracture: self.sound(173.0, 0.18, [
      { delay_ms: 0.0, pressure: 0.65, noise: 0.9 },
      { delay_ms: 18.0, pressure: 0.7, noise: 0.75 },
      { delay_ms: 54.0, pressure: 0.35, noise: 0.6 },
      { delay_ms: 87.0, pressure: 0.2, noise: 0.3 },
    ]),
    place: self.sound(96.0, 0.16, [
      { delay_ms: 0.0, pressure: 1.0, noise: 0.32 },
    ]),
  }
}

///|
let soft_contacts : ContactSounds = Timbre::{
  body_hz: 145.0, edge_hz: 1450.0, grit: 0.48,
}.contacts()

///|
let timber : Timbre = { body_hz: 345.0, edge_hz: 1100.0, grit: 0.12 }

///|
let timber_contacts : ContactSounds = timber.contacts()

///|
let latch_sound : Sound = timber.sound(105.0, 0.14, [
  { delay_ms: 0.0, pressure: 0.45, noise: 0.6 },
  { delay_ms: 42.0, pressure: 1.0, noise: 0.2 },
])

///|
let hard_contacts : ContactSounds = Timbre::{
  body_hz: 650.0, edge_hz: 2950.0, grit: 0.35,
}.contacts()

///|
let pickup_sound : Sound = Timbre::{
  body_hz: 230.0, edge_hz: 2100.0, grit: 0.25,
}.sound(
  89.0,
  0.14,
  [
    { delay_ms: 0.0, pressure: 0.0, noise: 1.0 },
    { delay_ms: 34.0, pressure: 1.0, noise: 0.26 },
  ],
  attack_ms=31.0,
)

///|
let windup_sound : Sound = Timbre::{
  body_hz: 820.0, edge_hz: 4100.0, grit: 0.82,
}.sound(
  232.0,
  0.17,
  [
    { delay_ms: 0.0, pressure: 0.2, noise: 0.55 },
    { delay_ms: 64.0, pressure: 0.1, noise: 0.85 },
    { delay_ms: 106.0, pressure: 0.25, noise: 1.0 },
  ],
  attack_ms=19.0,
)

///|
let melee_hit_sound : Sound = Timbre::{
  body_hz: 490.0, edge_hz: 3600.0, grit: 0.55,
}.sound(102.0, 0.18, [
  { delay_ms: 0.0, pressure: 1.0, noise: 0.8 },
  { delay_ms: 13.0, pressure: 0.55, noise: 0.35 },
])

///|
let shield_sound : Sound = Timbre::{
  body_hz: 190.0, edge_hz: 820.0, grit: 0.08,
}.sound(158.0, 0.18, [
  { delay_ms: 0.0, pressure: 1.0, noise: 0.52 },
  { delay_ms: 33.0, pressure: 0.55, noise: 0.38 },
])

///|
fn GameRuntime::sound_encounter(
  self : GameRuntime,
  event : @mob.EncounterEvent,
) -> Unit {
  self.sounds.push(match event {
    Windup(dx~, dz~) => {
      let yaw = self.player_runtime.yaw()
      let right = dz * @math.cos(yaw) - dx * @math.sin(yaw)
      let distance = (dx * dx + dz * dz).sqrt()
      let side = if self.perspective is FrontView(_) { -right } else { right }
      let pan = if distance > 0.0 { 0.65 * side / distance } else { 0.0 }
      { ..windup_sound, stereo: Some({ pan, }), }
    }
    Bite(Direct) => melee_hit_sound
    Bite(Guarded) => shield_sound
  })
}

///|
fn GameRuntime::sound_contact(
  self : GameRuntime,
  id : @schema.InternalID,
  action : ContactAction,
) -> Unit {
  guard @block.lookup_by_internal_id(id) is Some(block) else { return }
  let contacts = match block.impact_material() {
    Soft => soft_contacts
    Timber => timber_contacts
    Hard => hard_contacts
  }
  self.sounds.push(match action {
    Step => contacts.step
    Fracture => contacts.fracture
    Place => contacts.place
  })
}

///|
// Drain at both input and tick boundaries: even a pause before the next tick
// must not postpone a completed interaction until the game resumes.
fn GameRuntime::play_sounds(self : GameRuntime, play : (Sound) -> Unit) -> Unit {
  // The host updates its control state only after this tick returns.
  if !self.player_runtime.vitals().dead {
    for sound in self.sounds {
      play(sound)
    }
  }
  self.sounds.clear()
}
