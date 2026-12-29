///|
pub fn PlayerInventoryRuntime::consume_selected(
  self : PlayerInventoryRuntime,
) -> Bool {
  let snapshot = self.snapshot
  let index = snapshot.selected_hotbar_index
  guard in_survival_mode(snapshot.game_mode) &&
    snapshot.hotbar_slots[index] is Some(stack) else {
    false
  }
  let slot = if stack.count == 1 {
    None
  } else {
    Some({ ..stack, count: stack.count - 1, })
  }
  ignore(self.set_hotbar_slot(index, slot))
  true
}
