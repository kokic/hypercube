///|
pub fn use_item(target : UseTarget?, block : @schema.BlockPos) -> UseAction {
  match target {
    Some(KnownItem(item)) => item.use_action(ItemStack::from_item(item), block)
    Some(KnownBlock(_)) | None => Batch([BreakBlock(block)])
  }
}
