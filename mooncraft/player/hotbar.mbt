///|
/// Leave the ninth slot empty so a new player can switch to an empty hand.
fn starting_slots() -> FixedArray[InventoryStack?] {
  let slots : FixedArray[InventoryStack?] = FixedArray::make(
    INVENTORY_SLOT_COUNT, None,
  )
  for index, name in [
    "stone", "tnt", "classic.oak_log", "grass", "dirt", "sand",
    "sandstone_carved", "torch",
  ] {
    slots[index] = Some(InventoryStack::new(name, Block))
  }
  slots
}
