///|
fn InventoryStack::consume_one(self : InventoryStack) -> InventoryStack? {
  if self.count == 1 {
    None
  } else {
    Some({ ..self, count: self.count - 1, })
  }
}

///|
fn PlayerRuntime::take_selected(
  self : PlayerRuntime,
  restock~ : Bool = false,
) -> InventoryStack? {
  let snapshot = self.inventory.snapshot
  guard !self.vitals.dead && !snapshot.inventory_open &&
    in_survival_mode(snapshot.game_mode) &&
    snapshot.selected_slot() is Some(stack) else {
    None
  }
  let remaining = stack.consume_one()
  if restock && remaining is None {
    for i in HOTBAR_SLOT_COUNT..<snapshot.slots.length() {
      guard snapshot.slots[i] is Some(next) && next.same_item(stack) else { continue }
      self.commit_storage_transfer({ value: i, }, snapshot.selected_hotbar_index, {
        held: Some(next),
        stored: None,
      })
      return Some(stack)
    }
  }
  self.set_hotbar_slot(snapshot.selected_hotbar_index, remaining)
  Some({ ..stack, count: 1, })
}

///|
const PLACEMENT_INTERVAL : Double = 0.2

///|
/// Only a committed block placement starts a hold. Sowing also consumes
/// one unit, but is a single use even if seeds remain.
pub fn PlayerRuntime::consume_placement(
  self : PlayerRuntime,
  action : @item.UseOnAction,
) -> Unit {
  let building = action is PlaceBlock(..)
  ignore(self.take_selected(restock=building))
  if building && self.inventory.snapshot.selected_slot() is Some(_) {
    self.held_use = Building(0.0)
  }
}

///|
pub fn PlayerRuntime::repeat_placement(
  self : PlayerRuntime,
  delta : Double,
) -> @schema.UniqueID? {
  guard self.held_use is Building(elapsed) else { None }
  if elapsed + delta < PLACEMENT_INTERVAL {
    self.held_use = Building(elapsed + delta)
    return None
  }
  guard self.inventory.snapshot.held_item() is Some(KnownBlock(name)) else {
    self.held_use = Inactive
    return None
  }
  // Missed or blocked attempts also wait a full interval; never catch up.
  self.held_use = Building(0.0)
  Some(name)
}
