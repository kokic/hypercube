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
  let restored = self.inventory.restore(snapshot)
  self.apply_mode(restored.game_mode)
  restored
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
  index : Int32,
) -> PlayerInventorySnapshot {
  self.inventory.select_hotbar(index)
}

///|
pub fn PlayerRuntime::set_hotbar_slot(
  self : PlayerRuntime,
  index : Int32,
  slot : HotbarSlot?,
) -> PlayerInventorySnapshot {
  self.inventory.set_hotbar_slot(index, slot)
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
