///|
pub const STACK_LIMIT : Int32 = 64

///|
/// An occupied slot. Empty slots are None, never a zero-count stack.
#derive(Debug)
pub struct InventoryStack {
  target : @item.UseTarget
  count : Int32
}

///|
pub extend InventoryStack with Debug::{to_repr}

///|
fn InventoryStack::stack_limit(self : InventoryStack) -> Int32 {
  match self.target {
    KnownItem({ stackable: false, .. }) => 1
    KnownItem(_) | KnownBlock(_) => STACK_LIMIT
  }
}

///|
pub fn InventoryStack::parse(
  name : String,
  category : @item.Category,
  count~ : Int32 = 1,
) -> InventoryStack? {
  let target : @item.UseTarget = match category {
    Block => {
      guard @block.lookup_by_name(name) is Some({ category: Block, .. }) else {
        return None
      }
      KnownBlock(name)
    }
    Item => {
      guard @item.lookup_by_name(name) is Some({ category: Item, .. } as item) else {
        return None
      }
      KnownItem(item)
    }
    None => return None
  }
  let stack = InventoryStack::{ target, count, }
  guard count > 0 && count <= stack.stack_limit() else { None }
  Some(stack)
}

///|
pub fn InventoryStack::new(
  name : String,
  category : @item.Category,
  count~ : Int32 = 1,
) -> InventoryStack {
  InventoryStack::parse(name, category, count~).unwrap()
}
