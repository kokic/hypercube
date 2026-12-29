///|
pub fn PlayerRuntime::inventory_snapshot(
  self : PlayerRuntime,
) -> PlayerInventorySnapshot {
  self.inventory.snapshot()
}

///|
pub fn PlayerRuntime::restore_inventory(
  self : PlayerRuntime,
  snapshot : PlayerInventorySnapshot,
) -> PlayerInventorySnapshot {
  self.inventory.restore(snapshot)
  self.apply_mode(snapshot.game_mode)
  snapshot
}

///|
pub fn PlayerRuntime::set_game_mode(
  self : PlayerRuntime,
  mode : String,
) -> PlayerInventorySnapshot {
  let snapshot = self.inventory.set_game_mode(mode)
  self.apply_mode(snapshot.game_mode)
  snapshot
}

///|
fn PlayerRuntime::apply_mode(self : PlayerRuntime, mode : String) -> Unit {
  if !in_survival_mode(mode) {
    self.fall_start_y = None
  }
  if mode != "creative" {
    self.flying = false
  }
}

///|
/// Toggle creative flight. Has no effect outside creative mode.
pub fn PlayerRuntime::toggle_flight(self : PlayerRuntime) -> PlayerSnapshot {
  guard self.inventory.snapshot().game_mode == "creative" else {
    return self.snapshot()
  }
  self.flying = !self.flying
  self.velocity_y = 0.0
  self.fall_start_y = None
  self.snapshot()
}

///|
pub fn PlayerRuntime::select_hotbar(
  self : PlayerRuntime,
  index : HotbarIndex,
) -> Unit {
  self.inventory.snapshot = {
    ..self.inventory.snapshot,
    selected_hotbar_index: index,
  }
}

///|
pub fn PlayerRuntime::set_creative_slot(
  self : PlayerRuntime,
  index : HotbarIndex,
  stack : InventoryStack,
) -> Unit {
  guard self.inventory.snapshot.game_mode == "creative" &&
    !self.vitals.dead else { return }
  self.inventory.set_hotbar_slot(index, Some(stack))
}

///|
pub fn PlayerRuntime::replace_selected(
  self : PlayerRuntime,
  stack : InventoryStack,
) -> Unit {
  let selected = self.inventory.snapshot.selected_hotbar_index
  self.inventory.set_hotbar_slot(selected, Some(stack))
}

///|
pub fn PlayerRuntime::swap_inventory_slot(
  self : PlayerRuntime,
  index : StorageIndex,
) -> Unit {
  let snapshot = self.inventory.snapshot
  guard in_survival_mode(snapshot.game_mode) && !self.vitals.dead else {
    return
  }
  let slots = snapshot.slots.copy()
  slots.swap(snapshot.selected_hotbar_index.value, index.value)
  self.inventory.snapshot = { ..snapshot, slots, }
}

///|
pub fn PlayerRuntime::consume_selected(self : PlayerRuntime) -> Bool {
  self.inventory.consume_selected()
}

///|
pub fn PlayerRuntime::set_inventory_open(
  self : PlayerRuntime,
  open : Bool,
) -> PlayerInventorySnapshot {
  self.inventory.set_inventory_open(open)
}
