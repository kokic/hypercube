///|
priv enum ArrowSource {
  CreativeArrow
  StoredArrow(Int32)
}

///|
pub enum BowDraw {
  Started
  NoArrows
}

///|
fn InventoryStack::is_arrow(self : InventoryStack) -> Bool {
  self.target is KnownItem({ name: @item.ARROW, .. })
}

///|
pub fn PlayerRuntime::draw_bow(self : PlayerRuntime) -> BowDraw? {
  let inventory = self.inventory.snapshot
  guard self.held_use is Inactive && !self.vitals.dead && !inventory.inventory_open &&
    inventory.held_item() is Some(item) && item.is_shortbow() else { None }
  let source : ArrowSource = match inventory.game_mode {
    "creative" => CreativeArrow
    "survival" => {
      let slot = inventory.slots().search_by(slot => {
        slot is Some(stack) && stack.is_arrow()
      })
      guard slot is Some(index) else { return Some(NoArrows) }
      StoredArrow(index)
    }
    _ => return None
  }
  self.held_use = DrawingBow(source, 0.0)
  Some(Started)
}

///|
pub fn PlayerRuntime::bow_charge(self : PlayerRuntime) -> Double? {
  match self.held_use {
    DrawingBow(_, charge) => Some(charge)
    _ => None
  }
}

///|
/// Only a controlled button-up commits a shot. Interruptions clear held_use
/// without spending the arrow.
pub fn PlayerRuntime::finish_secondary(
  self : PlayerRuntime,
  launch_arrow : (Double, Bool) -> Unit,
) -> Unit {
  let held = self.held_use
  self.release_secondary()
  guard held is DrawingBow(source, charge) else { return }
  if source is StoredArrow(index) {
    // Pickups can grow this stack while the bow is drawn.
    let inventory = self.inventory.snapshot
    guard inventory.slots[index] is Some(stack) && stack.is_arrow() else { return }
    let slots = inventory.slots.copy()
    slots[index] = stack.consume_one()
    self.inventory.snapshot = { ..inventory, slots, }
  }
  self.apply_look_intent()
  launch_arrow(charge, source is StoredArrow(_))
}
