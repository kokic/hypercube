///|
fn InventoryStack::same_item(
  self : InventoryStack,
  other : InventoryStack,
) -> Bool {
  self.target.category() == other.target.category() &&
  self.target.name() == other.target.name()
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
