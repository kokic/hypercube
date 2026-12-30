///|
/// Maximum player health in hit points (20 points = ten hearts).
pub const MAX_HEALTH : Double = 20.0

///|
/// Maximum food level.
pub const MAX_HUNGER : Double = 20.0

///|
/// Maximum saturation carried over from food.
pub const MAX_SATURATION : Double = 5.0

///|
/// Seconds of breath before drowning damage begins.
pub const MAX_AIR : Double = 15.0

///|
/// Exhaustion accumulated before one saturation point is spent.
const EXHAUSTION_PER_SATURATION : Double = 4.0

///|
/// Hunger at or above which health naturally regenerates.
const REGEN_HUNGER_THRESHOLD : Double = 18.0

///|
/// Health restored per second while well fed.
const REGEN_PER_SECOND : Double = 0.5

///|
/// Fall distance that causes no damage.
const SAFE_FALL_DISTANCE : Double = 3.0

///|
/// Exhaustion gained per second while walking or sprinting.
const WALK_EXHAUSTION_PER_SECOND : Double = 0.05

///|
/// Additional exhaustion per second while sprinting.
const SPRINT_EXHAUSTION_PER_EXTRA : Double = 0.10

///|
/// Exhaustion added when a jump begins.
const JUMP_EXHAUSTION : Double = 0.2

///|
/// Damage per second while starving.
const STARVATION_PER_SECOND : Double = 0.25

///|
/// Damage per second once breath is exhausted underwater.
const DROWN_PER_SECOND : Double = 1.0

///|
/// Damage per second while the body is inside lava.
const LAVA_PER_SECOND : Double = 4.0

///|
/// Damage per second while touching a cactus.
const CACTUS_PER_SECOND : Double = 1.0

///|
/// Damage per second while below the world floor.
const VOID_PER_SECOND : Double = 4.0

///|
/// Seconds of immunity after a discrete hit lands.
const HURT_INVULNERABILITY : Double = 0.5

///|
/// Survival state for one player: hit points, food, breath, and timers.
#derive(Debug, ToJson, FromJson)
pub struct Vitals {
  health : Double
  hunger : Double
  saturation : Double
  exhaustion : Double
  air : Double
  hurt_timer : Double
  dead : Bool
}

///|
pub extend Vitals with Debug::{to_repr}

///|
pub extend Vitals with ToJson::{to_json}

///|
pub extend Vitals with FromJson::{from_json}

///|
#derive(Debug)
priv enum MovementPace {
  Idle
  Walk
  Sprint
}

///|
/// The player's surroundings and motion for one survival tick.
#derive(Debug)
struct VitalsContext {
  game_mode : String
  pace : MovementPace
  jumped : Bool
  on_ground : Bool
  fall_distance : Double
  head_in_water : Bool
  in_lava : Bool
  on_cactus : Bool
  below_world : Bool
}

///|
pub extend VitalsContext with Debug::{to_repr}

///|
/// A full, healthy starting state.
pub fn Vitals::full() -> Vitals {
  {
    health: MAX_HEALTH,
    hunger: MAX_HUNGER,
    saturation: MAX_SATURATION,
    exhaustion: 0.0,
    air: MAX_AIR,
    hurt_timer: 0.0,
    dead: false,
  }
}

///|
fn in_survival_mode(game_mode : String) -> Bool {
  game_mode == "survival"
}

///|
priv enum DamageCause {
  Hit
  RockshellBite
  Fall
  Starvation
  Drowning
  Lava
  Cactus
  Void
  Kill
}

///|
/// Spend exhaustion on saturation, then hunger. Returns the updated triple.
fn drain_exhaustion(
  hunger : Double,
  saturation : Double,
  exhaustion : Double,
) -> (Double, Double, Double) {
  let steps = (exhaustion / EXHAUSTION_PER_SATURATION).floor()
  guard steps > 0.0 else { (hunger, saturation, exhaustion) }
  let from_saturation = steps.min(saturation)
  let from_hunger = steps - from_saturation
  (
    (hunger - from_hunger).max(0.0),
    saturation - from_saturation,
    exhaustion - steps * EXHAUSTION_PER_SATURATION,
  )
}

///|
fn PlayerRuntime::take_damage(
  self : PlayerRuntime,
  cause : DamageCause,
  amount : Double,
) -> Unit {
  let before = self.vitals
  guard !before.dead && amount > 0.0 else { return }
  let hurt_timer = match cause {
    Hit | RockshellBite | Fall => {
      guard before.hurt_timer <= 0.0 else { return }
      HURT_INVULNERABILITY
    }
    Starvation | Drowning | Lava | Cactus | Void | Kill => before.hurt_timer
  }
  let health = (before.health - amount).clamp(min=0.0, max=MAX_HEALTH)
  self.vitals = { ..before, health, dead: health <= 0.0, hurt_timer, }
  if self.vitals.dead {
    self.held_use = Inactive
  }
  if health < before.health {
    self.injury = Some(cause)
  }
}

///|
/// Restore health without exceeding the maximum.
fn Vitals::heal(self : Vitals, amount : Double) -> Vitals {
  guard !self.dead else { self }
  { ..self, health: (self.health + amount).min(MAX_HEALTH), }
}

///|
/// Restore food from eating. No effect when dead or already full.
fn Vitals::eat(self : Vitals, food : @item.Food) -> Vitals? {
  guard !self.dead && self.hunger < MAX_HUNGER else { None }
  Some({
    ..self,
    hunger: (self.hunger + food.nutrition).min(MAX_HUNGER),
    saturation: (self.saturation + food.saturation).min(MAX_SATURATION),
  })
}

///|
/// Advance hunger, regeneration, breath, and contact damage for a live player.
fn PlayerRuntime::tick_vitals(
  self : PlayerRuntime,
  ctx : VitalsContext,
  delta : Double,
) -> Unit {
  // Only live ticks clear the previous hit. Death keeps its cause until respawn.
  self.injury = None
  let before = self.vitals
  guard in_survival_mode(ctx.game_mode) else {
    self.vitals = { ..before, air: MAX_AIR, hurt_timer: 0.0, }
    return
  }
  let movement_rate = match ctx.pace {
    Idle => 0.0
    Walk => WALK_EXHAUSTION_PER_SECOND
    Sprint => WALK_EXHAUSTION_PER_SECOND + SPRINT_EXHAUSTION_PER_EXTRA
  }
  let added_exhaustion = movement_rate * delta +
    (if ctx.jumped { JUMP_EXHAUSTION } else { 0.0 })
  let (hunger, saturation, exhaustion) = drain_exhaustion(
    before.hunger,
    before.saturation,
    before.exhaustion + added_exhaustion,
  )
  let health = if hunger >= REGEN_HUNGER_THRESHOLD && before.health < MAX_HEALTH {
    (before.health + REGEN_PER_SECOND * delta).min(MAX_HEALTH)
  } else {
    before.health
  }
  let air = if ctx.head_in_water {
    (before.air - delta).max(0.0)
  } else {
    MAX_AIR
  }
  self.vitals = { ..before, hunger, saturation, exhaustion, health, air, }
  if hunger <= 0.0 {
    self.take_damage(Starvation, STARVATION_PER_SECOND * delta)
  }
  if air <= 0.0 {
    self.take_damage(Drowning, DROWN_PER_SECOND * delta)
  }
  if ctx.in_lava {
    self.take_damage(Lava, LAVA_PER_SECOND * delta)
  }
  if ctx.on_cactus {
    self.take_damage(Cactus, CACTUS_PER_SECOND * delta)
  }
  if ctx.below_world {
    self.take_damage(Void, VOID_PER_SECOND * delta)
  }
  if ctx.on_ground && ctx.fall_distance > SAFE_FALL_DISTANCE {
    self.take_damage(Fall, (ctx.fall_distance - SAFE_FALL_DISTANCE).floor())
  }
  self.vitals = {
    ..self.vitals,
    hurt_timer: (self.vitals.hurt_timer - delta).max(0.0),
  }
}
