///|
/// Stage the entire yield without touching the live inventory. A partial fit
/// must leave both the block and all existing stacks intact.
pub fn PlayerInventorySnapshot::with_harvest(
  self : PlayerInventorySnapshot,
  id : @schema.InternalID,
) -> PlayerInventorySnapshot? {
  guard @block.harvest(id) is Some((item, count)) else { None }
  let staged = PlayerInventoryRuntime::{ snapshot: self, }
  let slot = HotbarSlot::new(item.name, item.category.tag())
  guard staged.insert_stack(slot, count) == 0 else { None }
  Some(staged.snapshot())
}
