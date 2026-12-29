///|
/// Placement states share the inventory item at state zero. A merged slab
/// represents two placements even though it occupies a single cell.
pub fn harvest(id : @schema.InternalID) -> (Block, Int32)? {
  guard lookup_by_internal_id(id) is Some(block) && block.is_selectable() &&
    block.name != "bedrock" else { None }
  guard lookup_by_internal_id(block.internal_id(state=0)) is Some(item) &&
    item.category == @item.Block else { None }
  let count = match block.shape {
    Slab if block.state == @genus.SLAB_DOUBLE_STATE => 2
    VerticalSlab if block.state == @genus.VERTICAL_SLAB_DOUBLE_STATE => 2
    _ => 1
  }
  Some((item, count))
}
