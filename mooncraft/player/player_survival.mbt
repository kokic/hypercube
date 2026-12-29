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
  self.vitals = self.vitals.apply_hit(amount)
  self.snapshot()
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
  guard inventory.hotbar_slots[inventory.selected_hotbar_index] is Some(slot) &&
    @item.item_food(slot.name, slot.category) is Some(food) &&
    self.vitals.eat(food) is Some(fed) else {
    false
  }
  guard self.inventory.consume_selected() else { false }
  self.vitals = fed
  true
}

///|
/// Kill the player and return the resulting snapshot.
pub fn PlayerRuntime::kill(self : PlayerRuntime) -> PlayerSnapshot {
  self.vitals = self.vitals.kill()
  self.snapshot()
}

///|
/// Return to the spawn point with full health and food.
pub fn PlayerRuntime::respawn(self : PlayerRuntime) -> PlayerSnapshot {
  self.position = self.spawn_position.copy()
  self.velocity_y = 0.0
  self.fall_start_y = None
  self.on_ground = false
  self.flying = false
  self.vitals = Vitals::full()
  self.clear_input()
  self.snapshot()
}
