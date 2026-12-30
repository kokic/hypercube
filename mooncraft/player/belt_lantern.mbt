///|
#derive(Debug)
pub struct BeltLantern {
  stack : InventoryStack
  luminance : Int32
}

///|
fn BeltLantern::from_block(name : @schema.UniqueID) -> BeltLantern? {
  guard @block.lookup_by_name(name)
    is Some({ category: Block, shape: Lantern, luminance, .. }) else {
    None
  }
  Some({ stack: { target: KnownBlock(name), count: 1, }, luminance, })
}

///|
fn InventoryStack::lantern(self : InventoryStack) -> BeltLantern? {
  guard self.target is KnownBlock(name) else { None }
  BeltLantern::from_block(name)
}

///|
pub fn PlayerInventorySnapshot::selected_lantern(
  self : PlayerInventorySnapshot,
) -> BeltLantern? {
  self.selected_slot().bind(InventoryStack::lantern)
}

///|
pub fn PlayerInventorySnapshot::can_move_belt_lantern(
  self : PlayerInventorySnapshot,
) -> Bool {
  match self.belt_lantern {
    None => self.selected_lantern() is Some(_)
    Some(lantern) => self.slots().any(slot => {
      match slot {
        None => true
        Some(stack) => stack.can_merge(lantern.stack)
      }
    })
  }
}

///|
pub fn PlayerRuntime::set_belt_lantern(self : PlayerRuntime, equip : Bool) -> Unit {
  guard self.can_access_storage() else { return }
  let snapshot = self.inventory.snapshot
  let slots = snapshot.slots.copy()
  let belt_lantern = match (equip, snapshot.belt_lantern) {
    (true, None) => {
      guard snapshot.selected_slot() is Some(stack) &&
        stack.lantern() is Some(lantern) else {
        return
      }
      slots[snapshot.selected_hotbar_index.value] = stack.consume_one()
      Some(lantern)
    }
    (false, Some({ stack, .. })) => {
      guard insert_into_slots(slots.mut_view(), stack, stack.count) == 0 else {
        return
      }
      None
    }
    _ => return
  }
  self.inventory.snapshot = { ..snapshot, slots, belt_lantern, }
}
