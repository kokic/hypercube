///|
pub const HOTBAR_SLOT_COUNT : Int32 = 9

///|
const INVENTORY_SLOT_COUNT : Int32 = HOTBAR_SLOT_COUNT * 4

///|
#derive(Debug)
pub struct HotbarIndex {
  value : Int32
}

///|
pub fn HotbarIndex::parse(index : Int32) -> HotbarIndex? {
  guard index >= 0 && index < HOTBAR_SLOT_COUNT else { None }
  Some({ value: index, })
}

///|
/// Storage uses absolute inventory indices, never hotbar-relative offsets.
struct StorageIndex {
  value : Int32
}

///|
pub fn StorageIndex::parse(index : Int32) -> StorageIndex? {
  guard index >= HOTBAR_SLOT_COUNT && index < INVENTORY_SLOT_COUNT else { None }
  Some({ value: index, })
}

///|
/// Published snapshots are immutable: edit a copy of the slots and commit it
/// only when the whole operation succeeds.
#derive(Debug)
pub struct PlayerInventorySnapshot {
  game_mode : String
  selected_hotbar_index : HotbarIndex
  priv slots : FixedArray[InventoryStack?]
  inventory_open : Bool
}

///|
pub extend PlayerInventorySnapshot with Debug::{to_repr}

///|
pub fn PlayerInventorySnapshot::slots(
  self : PlayerInventorySnapshot,
) -> ArrayView[InventoryStack?] {
  self.slots[:]
}

///|
pub fn PlayerInventorySnapshot::held_item(
  self : PlayerInventorySnapshot,
) -> @item.UseTarget? {
  self.selected_slot().map(stack => stack.target)
}

///|
fn PlayerInventorySnapshot::selected_slot(
  self : PlayerInventorySnapshot,
) -> InventoryStack? {
  self.slots[self.selected_hotbar_index.value]
}

///|
struct PlayerInventoryRuntime {
  mut snapshot : PlayerInventorySnapshot
}

///|
pub(all) enum StartingGameMode {
  Creative
  Survival
}

///|
let starting_modes : FixedArray[StartingGameMode] = [Creative, Survival]

///|
fn StartingGameMode::name(self : StartingGameMode) -> String {
  match self {
    Creative => "creative"
    Survival => "survival"
  }
}

///|
pub fn StartingGameMode::parse(name : String) -> StartingGameMode? {
  for mode in starting_modes {
    if mode.name() == name {
      return Some(mode)
    }
  }
  None
}

///|
pub fn starting_game_mode_names() -> FixedArray[String] {
  starting_modes.map(StartingGameMode::name)
}

///|
pub let game_modes : ReadOnlyArray[String] = ReadOnlyArray::from_iter(
  starting_game_mode_names().iter().concat(Iter::singleton("spectator")),
)

///|
pub fn PlayerInventoryRuntime::new(
  mode : StartingGameMode,
) -> PlayerInventoryRuntime {
  {
    snapshot: {
      game_mode: mode.name(),
      selected_hotbar_index: { value: 0, },
      slots: starting_slots(mode),
      inventory_open: false,
    },
  }
}

///|
pub fn PlayerInventoryRuntime::snapshot(
  self : PlayerInventoryRuntime,
) -> PlayerInventorySnapshot {
  self.snapshot
}

///|
fn PlayerInventoryRuntime::set_game_mode(
  self : PlayerInventoryRuntime,
  game_mode : String,
) -> PlayerInventorySnapshot {
  guard game_modes.contains(game_mode) else { self.snapshot }
  self.snapshot = { ..self.snapshot, game_mode, }
  self.snapshot
}

///|
fn PlayerInventoryRuntime::set_hotbar_slot(
  self : PlayerInventoryRuntime,
  index : HotbarIndex,
  slot : InventoryStack?,
) -> Unit {
  let slots = self.snapshot.slots.copy()
  slots[index.value] = slot
  self.snapshot = { ..self.snapshot, slots, }
}

///|
fn PlayerInventoryRuntime::set_inventory_open(
  self : PlayerInventoryRuntime,
  open : Bool,
) -> PlayerInventorySnapshot {
  self.snapshot = { ..self.snapshot, inventory_open: open, }
  self.snapshot
}

///|
pub fn PlayerInventoryRuntime::from_snapshot(
  snapshot : PlayerInventorySnapshot,
) -> PlayerInventoryRuntime {
  { snapshot, }
}
