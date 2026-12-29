///|
pub struct HarvestItem {
  name : @schema.UniqueID
  category : @item.Category
}

///|
pub fn harvest(id : @schema.InternalID) -> (HarvestItem, Int32)? {
  guard lookup_by_internal_id(id) is Some(block) && block.is_selectable() &&
    block.name != "bedrock" else { None }
  if block.name == "fruiting_oak_leaves" {
    let apple = @item.lookup_by_name("apple").unwrap()
    return Some(({ name: apple.name, category: apple.category }, 1))
  }
  // Placement states share the inventory item at state zero.
  guard lookup_by_internal_id(block.internal_id(state=0)) is Some(item) &&
    item.category == @item.Block else { None }
  let count = match block.shape {
    Slab if block.state == @genus.SLAB_DOUBLE_STATE => 2
    VerticalSlab if block.state == @genus.VERTICAL_SLAB_DOUBLE_STATE => 2
    _ => 1
  }
  Some(({ name: item.name, category: item.category }, count))
}
