///|
fn starting_slots(mode : StartingGameMode) -> FixedArray[InventoryStack?] {
  let slots : FixedArray[InventoryStack?] = FixedArray::make(
    INVENTORY_SLOT_COUNT, None,
  )
  guard mode is Creative else { return slots }
  // Leave the ninth slot empty so a creative player can switch to an empty hand.
  for index, name in [
    "stone", "tnt", "classic.oak_log", "grass", "dirt", "sand",
    "sandstone_carved", "torch",
  ] {
    slots[index] = Some(InventoryStack::new(name, Block))
  }
  slots
}
