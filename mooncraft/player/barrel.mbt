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
  self.set_hotbar_slot(selected, change.held)
  Some({ ..barrel, slots, })
}

///|
enum BarrelTransferSource {
  FromBarrel(BarrelIndex)
  FromPlayer(Int32)
}

///|
pub fn BarrelTransferSource::parse(
  source : String,
  index : Int32,
) -> BarrelTransferSource? {
  match source {
    "barrel" => BarrelIndex::parse(index).map(slot => FromBarrel(slot))
    "player" if index >= 0 && index < INVENTORY_SLOT_COUNT => Some(FromPlayer(index))
    _ => None
  }
}

///|
pub fn PlayerRuntime::transfer_barrel_stack(
  self : PlayerRuntime,
  barrel : BarrelInventory,
  source : BarrelTransferSource,
) -> BarrelInventory? {
  let snapshot = self.inventory.snapshot
  guard in_survival_mode(snapshot.game_mode) && self.can_access_storage() else {
    None
  }
  fn move_stack(
    from : FixedArray[InventoryStack?],
    index : Int32,
    to : FixedArray[InventoryStack?],
  ) -> Bool {
    guard from[index] is Some(stack) else { false }
    let left = insert_into_slots(to.mut_view(), stack, stack.count)
    guard left < stack.count else { false }
    from[index] = if left == 0 { None } else { Some({ ..stack, count: left, }) }
    true
  }
  let player_slots = snapshot.slots.copy()
  let barrel_slots = barrel.slots.copy()
  let moved = match source {
    FromBarrel(index) => move_stack(barrel_slots, index.value, player_slots)
    FromPlayer(index) => move_stack(player_slots, index, barrel_slots)
  }
  guard moved else { None }
  self.release_secondary()
  self.inventory.snapshot = { ..snapshot, slots: player_slots, }
  Some({ ..barrel, slots: barrel_slots, })
}
