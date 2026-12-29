///|
pub const HOTBAR_STACK_LIMIT : Int32 = 64

///|
pub fn HotbarSlot::stack_limit(self : HotbarSlot) -> Int32 {
  if self.category == @item.Category::Block.tag() ||
    (self.category == @item.Category::Item.tag() &&
    @item.lookup_by_name(self.name) is Some({ stackable: true, .. })) {
    HOTBAR_STACK_LIMIT
  } else {
    1
  }
}
