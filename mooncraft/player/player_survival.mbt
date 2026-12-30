///|
pub fn PlayerRuntime::vitals(self : PlayerRuntime) -> Vitals {
  self.vitals
}

///|
/// Apply a discrete hit and return the resulting snapshot.
pub fn PlayerRuntime::apply_damage(
  self : PlayerRuntime,
  amount : Double,
) -> PlayerSnapshot {
  self.take_damage(Hit, amount)
  self.snapshot()
}

///|
pub fn PlayerRuntime::rockshell_bite(self : PlayerRuntime) -> Unit {
  self.take_damage(RockshellBite, 3.0)
}

///|
/// Restore health and return the resulting snapshot.
pub fn PlayerRuntime::heal(
  self : PlayerRuntime,
  amount : Double,
) -> PlayerSnapshot {
  self.vitals = self.vitals.heal(amount)
  self.snapshot()
}

///|
/// Neither the stack nor the player's vitals may change on a failed meal.
pub fn PlayerRuntime::try_eat_selected(self : PlayerRuntime) -> Bool {
  let inventory = self.inventory.snapshot()
  guard inventory.selected_slot() is Some(slot) &&
    slot.target.food() is Some(food) &&
    self.vitals.eat(food) is Some(fed) else {
    false
  }
  guard self.take_selected() is Some(_) else { false }
  self.vitals = fed
  true
}

///|
/// Kill the player and return the resulting snapshot.
pub fn PlayerRuntime::kill(self : PlayerRuntime) -> PlayerSnapshot {
  self.take_damage(Kill, self.vitals.health)
  self.snapshot()
}

///|
/// Restore the player only after resolving a safe landing in resident terrain.
pub fn PlayerRuntime::respawn(self : PlayerRuntime, site : SpawnLanding) -> Unit {
  self.position = site.position
  self.velocity_y = 0.0
  self.fall_start_y = None
  self.on_ground = false
  self.flying = false
  self.vitals = Vitals::full()
  self.injury = None
  self.reset_travel()
}
