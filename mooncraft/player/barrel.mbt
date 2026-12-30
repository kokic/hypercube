///|
pub const BARREL_SLOT_COUNT : Int32 = 18

///|
priv struct BarrelIndex {
  value : Int32
}

///|
fn BarrelIndex::parse(index : Int32) -> BarrelIndex? {
  guard index >= 0 && index < BARREL_SLOT_COUNT else { None }
  Some({ value: index, })
}

///|
#derive(Debug)
pub struct BarrelInventory {
  pos : @schema.BlockPos
  priv slots : FixedArray[InventoryStack?]
}

///|
pub extend BarrelInventory with Debug::{to_repr}

///|
pub fn BarrelInventory::empty(pos : @schema.BlockPos) -> BarrelInventory {
  { pos, slots: FixedArray::make(BARREL_SLOT_COUNT, None), }
}

///|
fn BarrelInventory::parse(
  pos : @schema.BlockPos,
  slots : ArrayView[InventoryStack?],
) -> BarrelInventory? {
  guard slots.length() == BARREL_SLOT_COUNT &&
    slots.any(slot => slot is Some(_)) else {
    None
  }
  Some({ pos, slots: FixedArray::from_array(slots), })
}

///|
pub fn BarrelInventory::slots(
  self : BarrelInventory,
) -> ArrayView[InventoryStack?] {
  self.slots[:]
}

///|
/// None means no transfer. An emptied barrel still carries its position so
/// the world can retire its entry when committing the new snapshot.
fn PlayerRuntime::interact_barrel(
  self : PlayerRuntime,
  barrel : BarrelInventory,
  index : BarrelIndex,
  action : StorageAction,
) -> BarrelInventory? {
  guard self.storage_transfer(barrel.slots[index.value], action, ReadWrite)
    is Some(change) else {
    None
  }
  let slots = barrel.slots.copy()
  slots[index.value] = change.stored
  let selected = self.inventory.snapshot.selected_hotbar_index
  self.inventory.set_hotbar_slot(selected, change.held)
  Some({ ..barrel, slots, })
}
