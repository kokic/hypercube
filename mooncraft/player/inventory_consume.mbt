///|
fn InventoryStack::consume_one(self : InventoryStack) -> InventoryStack? {
  if self.count == 1 {
    None
  } else {
    Some({ ..self, count: self.count - 1, })
  }
}

///|
pub fn PlayerRuntime::take_selected(self : PlayerRuntime) -> InventoryStack? {
  let snapshot = self.inventory.snapshot
  guard !self.vitals.dead && !snapshot.inventory_open &&
    in_survival_mode(snapshot.game_mode) &&
    snapshot.selected_slot() is Some(stack) else {
    None
  }
  self.inventory.set_hotbar_slot(
    snapshot.selected_hotbar_index,
    stack.consume_one(),
  )
  Some({ ..stack, count: 1, })
}
