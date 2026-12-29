///|
/// `amount` is the total number of units, not the number of stacks.
/// Merge before filling holes so the player keeps as many free slots as possible.
pub fn PlayerInventoryRuntime::insert_stack(
  self : PlayerInventoryRuntime,
  item : HotbarSlot,
  amount : Int32,
) -> Int32 {
  guard amount > 0 else { 0 }
  let snapshot = self.snapshot
  guard in_survival_mode(snapshot.game_mode) else { amount }
  let limit = item.stack_limit()
  let slots = snapshot.hotbar_slots.copy()
  let remaining = for i = 0, left = amount; i < slots.length() && left > 0; {
    guard slots[i] is Some(stack) && stack.name == item.name &&
      stack.category == item.category && stack.count < limit else {
      continue i + 1, left
    }
    let added = left.min(limit - stack.count)
    slots[i] = Some({ ..stack, count: stack.count + added, })
    continue i + 1, left - added
  } nobreak {
    left
  }
  let remainder = for i = 0, left = remaining; i < slots.length() && left > 0; {
    guard slots[i] is None else { continue i + 1, left }
    let added = left.min(limit)
    slots[i] = Some({ ..item, count: added, })
    continue i + 1, left - added
  } nobreak {
    left
  }
  if remainder < amount {
    self.snapshot = { ..snapshot, hotbar_slots: slots, }
  }
  remainder
}
