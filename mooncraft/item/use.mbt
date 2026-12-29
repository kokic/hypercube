///|
pub fn use_item(
  target : UseTarget?,
  block : Array[Int32],
) -> UseAction {
  guard block.length() >= 3 else { UseAction::None }
  // Tool speed and durability are not modeled yet.
  match target {
    Some(KnownItem(item)) => item.use_action(ItemStack::from_item(item), block)
    Some(KnownBlock(_)) | None =>
      UseAction::Batch([
        UseAction::BreakBlock(wx=block[0], wy=block[1], wz=block[2]),
      ])
  }
}
