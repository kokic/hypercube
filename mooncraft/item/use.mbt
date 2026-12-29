///|
pub fn use_item(
  name : String,
  category : String,
  block : Array[Int32],
) -> UseAction {
  guard block.length() >= 3 else { UseAction::None }
  // Tool speed and durability are not modeled yet.
  match UseTarget::from_wire(name, category) {
    KnownItem(item) => item.use_action(ItemStack::from_item(item), block)
    KnownBlock(_) | Empty =>
      UseAction::Batch([
        UseAction::BreakBlock(wx=block[0], wy=block[1], wz=block[2]),
      ])
    Unknown => UseAction::None
  }
}
