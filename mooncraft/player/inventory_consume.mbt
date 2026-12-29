///|
fn PlayerInventoryRuntime::consume_selected(
  self : PlayerInventoryRuntime,
) -> Bool {
  let snapshot = self.snapshot
  guard in_survival_mode(snapshot.game_mode) &&
    snapshot.selected_slot() is Some(stack) else {
    false
  }
  let slot = if stack.count == 1 {
    None
  } else {
    Some({ ..stack, count: stack.count - 1, })
  }
  self.set_hotbar_slot(snapshot.selected_hotbar_index, slot)
  true
}
