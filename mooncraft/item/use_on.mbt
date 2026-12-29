///|
pub fn use_item_on(
  target : UseTarget?,
  block : Array[Int32],
  prev : Array[Int32],
  click : (Float, Float, Float),
) -> UseOnAction {
  match @shape.FaceName::from_adjacent_blocks(block, prev) {
    None => UseOnAction::None
    Some(face) =>
      match target {
        Some(KnownItem(item)) =>
          item.use_on(
            ItemStack::from_item(item),
            block[0],
            block[1],
            block[2],
            face,
            click,
          )
        Some(KnownBlock(block_name)) =>
          PlaceBlock(
            target_wx=block[0],
            target_wy=block[1],
            target_wz=block[2],
            face~,
            name=block_name,
            require_air=true,
            click~,
          )
        None => ReorientBlock(wx=block[0], wy=block[1], wz=block[2], face~)
      }
  }
}
