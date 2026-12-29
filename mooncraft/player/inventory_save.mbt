///|
impl ToJson for InventoryStack with fn to_json(self) {
  let fields : Map[String, Json] = {
    "name": Json::string(self.target.name()),
    "category": Json::string(self.target.category().tag()),
  }
  if self.count > 1 {
    fields["count"] = ToJson::to_json(self.count)
  }
  Json::object(fields)
}

///|
impl FromJson for InventoryStack with fn from_json(json, path) {
  guard json is { "name": String(name), "category": String(category), .. } else {
    raise path.error("Expected an inventory stack")
  }
  let count : Int32 = match json {
    { "count": value, .. } => FromJson::from_json(value, path.add_key("count"))
    _ => 1
  }
  guard @item.Category::from_tag(category) is Some(kind) &&
    InventoryStack::parse(name, kind, count~) is Some(stack) else {
    raise path.error("Invalid inventory stack: \{count} x \{category} \{name}")
  }
  stack
}

///|
pub extend PlayerInventorySnapshot with ToJson::{to_json}

///|
pub extend PlayerInventorySnapshot with FromJson::{from_json}

///|
/// The wire field starts with a complete hotbar. Only the empty suffix of
/// storage may be omitted; interior holes preserve absolute slot positions.
pub impl ToJson for PlayerInventorySnapshot with fn to_json(self) {
  let length = for n = self.slots.length(); n > HOTBAR_SLOT_COUNT; {
    guard self.slots[n - 1] is None else { break n }
    continue n - 1
  } nobreak {
    HOTBAR_SLOT_COUNT
  }
  Json::object({
    "game_mode": Json::string(self.game_mode),
    "selected_hotbar_index": ToJson::to_json(self.selected_hotbar_index.value),
    "hotbar_slots": ToJson::to_json(self.slots[:length]),
    "inventory_open": ToJson::to_json(self.inventory_open),
  })
}

///|
pub impl FromJson for PlayerInventorySnapshot with fn from_json(json, path) {
  guard json is {
    "game_mode": String(game_mode),
    "selected_hotbar_index": selected,
    "hotbar_slots": Array(entries),
    "inventory_open": open,
    ..
  } && game_modes.contains(game_mode) else {
    raise path.error("Invalid player inventory")
  }
  let selected_path = path.add_key("selected_hotbar_index")
  let index : Int32 = FromJson::from_json(selected, selected_path)
  guard HotbarIndex::parse(index) is Some(selected_hotbar_index) else {
    raise selected_path.error("Expected a hotbar index")
  }
  let slots_path = path.add_key("hotbar_slots")
  guard entries.length() >= HOTBAR_SLOT_COUNT &&
    entries.length() <= INVENTORY_SLOT_COUNT else {
    raise slots_path.error("Invalid inventory size")
  }
  let slots : FixedArray[InventoryStack?] = FixedArray::make(
    INVENTORY_SLOT_COUNT, None,
  )
  for i, entry in entries {
    slots[i] = FromJson::from_json(entry, slots_path.add_index(i))
  }
  {
    game_mode,
    selected_hotbar_index,
    slots,
    inventory_open: FromJson::from_json(open, path.add_key("inventory_open")),
  }
}
