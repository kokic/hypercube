///|
fn InventoryStack::same_item(
  self : InventoryStack,
  other : InventoryStack,
) -> Bool {
  self.matches_target(other.target)
}

///|
fn InventoryStack::matches_target(
  self : InventoryStack,
  target : @item.UseTarget,
) -> Bool {
  self.target.category() == target.category() && self.target.name() == target.name()
}

///|
/// Return only the portion that must remain in the world.
fn PlayerRuntime::pick_up(
  self : PlayerRuntime,
  stack : InventoryStack,
  on_pickup : () -> Unit,
) -> InventoryStack? {
  let snapshot = self.inventory.snapshot
  guard in_survival_mode(snapshot.game_mode) && !self.vitals.dead else {
    return Some(stack)
  }
  let slots = snapshot.slots.copy()
  let left = insert_into_slots(slots, stack, stack.count)
  guard left < stack.count else { return Some(stack) }
  self.inventory.snapshot = { ..snapshot, slots, }
  on_pickup()
  if left == 0 { None } else { Some({ ..stack, count: left, }) }
}

///|
/// Merge across the entire inventory before filling holes, hotbar first.
fn insert_into_slots(
  slots : FixedArray[InventoryStack?],
  item : InventoryStack,
  amount : Int32,
) -> Int32 {
  let limit = item.stack_limit()
  let remaining = for i = 0, left = amount; i < slots.length() && left > 0; {
    guard slots[i] is Some(stack) && stack.same_item(item) &&
      stack.count < limit else {
      continue i + 1, left
    }
    let added = left.min(limit - stack.count)
    slots[i] = Some({ ..stack, count: stack.count + added, })
    continue i + 1, left - added
  } nobreak {
    left
  }
  for i = 0, left = remaining; i < slots.length() && left > 0; {
    guard slots[i] is None else { continue i + 1, left }
    let added = left.min(limit)
    slots[i] = Some({ ..item, count: added, })
    continue i + 1, left - added
  } nobreak {
    left
  }
}
