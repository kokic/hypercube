///|
pub const HOTBAR_SLOT_COUNT : Int32 = 9

///|
/// An occupied slot. Empty slots are represented by None, never by count zero.
#derive(Debug)
pub struct HotbarSlot {
  name : String
  category : String
  count : Int32
}

///|
pub extend HotbarSlot with Debug::{to_repr}

///|
pub extend HotbarSlot with ToJson::{to_json}

///|
pub extend HotbarSlot with FromJson::{from_json}

///|
pub impl ToJson for HotbarSlot with fn to_json(self) {
  let fields : Map[String, Json] = {
    "name": Json::string(self.name),
    "category": Json::string(self.category),
  }
  if self.count > 1 {
    fields["count"] = ToJson::to_json(self.count)
  }
  Json::object(fields)
}

///|
pub impl FromJson for HotbarSlot with fn from_json(json, path) {
  guard json is { "name": String(name), "category": String(category), .. } else {
    raise path.error("Expected a hotbar entry")
  }
  let count : Int32 = match json {
    { "count": value, .. } => FromJson::from_json(value, path.add_key("count"))
    _ => 1
  }
  guard HotbarSlot::from_parts(name, category, count) is Some(slot) else {
    raise path.error("Invalid stack size for \{name}: \{count}")
  }
  slot
}

///|
fn HotbarSlot::from_parts(
  name : String,
  category : String,
  count : Int32,
) -> HotbarSlot? {
  let slot = HotbarSlot::{ name, category, count, }
  guard count > 0 && count <= slot.stack_limit() else { None }
  Some(slot)
}

///|
pub fn HotbarSlot::new(
  name : String,
  category : String,
  count~ : Int32 = 1,
) -> HotbarSlot {
  HotbarSlot::from_parts(name, category, count).unwrap()
}

///|
/// Serializable player-owned UI state. Browser controls render this snapshot;
/// they do not own hotbar selection or inventory visibility.
#derive(Debug, ToJson, FromJson)
pub struct PlayerInventorySnapshot {
  game_mode : String
  selected_hotbar_index : Int32
  hotbar_slots : Array[HotbarSlot?]
  inventory_open : Bool
}

///|
pub extend PlayerInventorySnapshot with Debug::{to_repr}

///|
pub extend PlayerInventorySnapshot with ToJson::{to_json}

///|
pub extend PlayerInventorySnapshot with FromJson::{from_json}

///|
pub struct PlayerInventoryRuntime {
  mut snapshot : PlayerInventorySnapshot
}

///|
pub let game_modes : ReadOnlyArray[String] = [
  "creative", "survival", "spectator",
]

///|
fn normalize_game_mode(mode : String) -> String {
  if game_modes.contains(mode) {
    mode
  } else {
    "creative"
  }
}

///|
pub fn clamp_hotbar_index(index : Int32) -> Int32 {
  if index < 0 {
    0
  } else if index >= HOTBAR_SLOT_COUNT {
    HOTBAR_SLOT_COUNT - 1
  } else {
    index
  }
}

///|
fn normalized_slots(slots : Array[HotbarSlot?]) -> Array[HotbarSlot?] {
  let out : Array[HotbarSlot?] = []
  for index in 0..<HOTBAR_SLOT_COUNT {
    out.push(slots.get(index).unwrap_or(None))
  }
  out
}

///|
pub fn PlayerInventoryRuntime::new(
  game_mode~ : String = "creative",
  slots~ : Array[HotbarSlot?] = [],
) -> PlayerInventoryRuntime {
  {
    snapshot: {
      game_mode: normalize_game_mode(game_mode),
      selected_hotbar_index: 0,
      hotbar_slots: normalized_slots(slots),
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
pub fn PlayerInventoryRuntime::set_game_mode(
  self : PlayerInventoryRuntime,
  game_mode : String,
) -> PlayerInventorySnapshot {
  let snapshot = self.snapshot
  self.snapshot = { ..snapshot, game_mode: normalize_game_mode(game_mode), }
  self.snapshot
}

///|
pub fn PlayerInventoryRuntime::select_hotbar(
  self : PlayerInventoryRuntime,
  index : Int32,
) -> PlayerInventorySnapshot {
  let snapshot = self.snapshot
  self.snapshot = {
    ..snapshot,
    selected_hotbar_index: clamp_hotbar_index(index),
  }
  self.snapshot
}

///|
pub fn PlayerInventoryRuntime::set_hotbar_slot(
  self : PlayerInventoryRuntime,
  index : Int32,
  slot : HotbarSlot?,
) -> PlayerInventorySnapshot {
  let slots = self.snapshot.hotbar_slots.copy()
  slots[clamp_hotbar_index(index)] = slot
  self.snapshot = { ..self.snapshot, hotbar_slots: slots, }
  self.snapshot
}

///|
pub fn PlayerInventoryRuntime::set_inventory_open(
  self : PlayerInventoryRuntime,
  open : Bool,
) -> PlayerInventorySnapshot {
  let snapshot = self.snapshot
  self.snapshot = { ..snapshot, inventory_open: open, }
  self.snapshot
}

///|
pub fn PlayerInventoryRuntime::restore(
  self : PlayerInventoryRuntime,
  snapshot : PlayerInventorySnapshot,
) -> PlayerInventorySnapshot {
  self.snapshot = {
    game_mode: normalize_game_mode(snapshot.game_mode),
    selected_hotbar_index: clamp_hotbar_index(snapshot.selected_hotbar_index),
    hotbar_slots: normalized_slots(snapshot.hotbar_slots),
    inventory_open: snapshot.inventory_open,
  }
  self.snapshot
}
