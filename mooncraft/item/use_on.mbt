///|
pub fn use_item_on(
  target : UseTarget?,
  block : @schema.BlockPos,
  face : @shape.FaceName,
  click : (Float, Float, Float),
) -> UseOnAction {
  match target {
    Some(KnownItem(item)) => (item.profile.use_on_action)(block, face)
    Some(KnownBlock(name)) => PlaceBlock(target=block, face~, name~, click~)
    None => EmptyHand(block, face)
  }
}
