///|
/// Stage the entire yield without touching the live inventory. A partial fit
/// must leave both the block and all existing stacks intact.
pub fn PlayerInventorySnapshot::with_harvest(
  self : PlayerInventorySnapshot,
  id : @schema.InternalID,
) -> PlayerInventorySnapshot? {
  guard in_survival_mode(self.game_mode) &&
    @block.harvest(id) is Some((item, count)) else { None }
  let stack = InventoryStack::new(item.name, item.category)
  let slots = self.slots.copy()
  guard insert_into_slots(slots, stack, count) == 0 else { None }
  Some({ ..self, slots, })
}
