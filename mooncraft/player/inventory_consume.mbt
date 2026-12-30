///|
pub fn PlayerRuntime::take_selected(self : PlayerRuntime) -> InventoryStack? {
  let snapshot = self.inventory.snapshot
  guard !self.vitals.dead && !snapshot.inventory_open &&
    in_survival_mode(snapshot.game_mode) &&
    snapshot.selected_slot() is Some(stack) else {
    None
  }
  let slot = if stack.count == 1 {
    None
  } else {
    Some({ ..stack, count: stack.count - 1, })
  }
  self.inventory.set_hotbar_slot(snapshot.selected_hotbar_index, slot)
  Some({ ..stack, count: 1, })
}
