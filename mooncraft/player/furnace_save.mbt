///|
#derive(ToJson, FromJson)
priv struct SavedFurnace {
  x : Int32
  y : Int32
  z : Int32
  slots : Array[InventoryStack?]
  burn_ticks : Int32
  work_ticks : Int32
}

///|
pub impl ToJson for FurnaceInventory with fn to_json(self) {
  let { x, y, z, } = self.pos
  ToJson::to_json(SavedFurnace::{
    x,
    y,
    z,
    slots: self.slots().to_owned(),
    burn_ticks: self.burn_ticks,
    work_ticks: self.work_ticks(),
  })
}

///|
// Remaining heat belongs to the unit already consumed, not the current slot.
let max_fuel_ticks : Int32 = furnace_fuels
  .iter()
  .fold(init=0, (longest, rule) => longest.max(rule.ticks))

///|
pub impl FromJson for FurnaceInventory with fn from_json(json, path) {
  let saved : SavedFurnace = FromJson::from_json(json, path)
  let pos = @schema.BlockPos(saved.x, saved.y, saved.z)
  guard saved.slots is [input, fuel, output] &&
    FurnaceInventory::empty(pos).with_slot(Input, input) is Some(loaded) &&
    loaded.with_slot(Fuel, fuel) is Some(fueled) else {
    raise path.add_key("slots").error("Invalid furnace contents")
  }
  // Output is take-only during play and can outlast the input that made it.
  if output is Some(stack) &&
    !smelting_recipes.iter().any(recipe => stack.same_item(recipe.product)) {
    raise path.add_key("slots").add_index(2).error("Invalid furnace product")
  }
  // Ignition always spends at least one tick before publishing a snapshot.
  guard saved.burn_ticks >= 0 && saved.burn_ticks < max_fuel_ticks else {
    raise path.add_key("burn_ticks").error("Invalid remaining furnace heat")
  }
  let furnace = { ..fueled, output, burn_ticks: saved.burn_ticks, }
  guard !furnace.is_empty() else {
    raise path.error("Expected a non-empty furnace")
  }
  guard saved.work_ticks != 0 else { return furnace }
  guard saved.work_ticks > 0 && saved.work_ticks < SMELT_TICKS &&
    furnace.batch() is Some({ input, .. }) else {
    raise path.add_key("work_ticks").error("Invalid furnace progress")
  }
  { ..furnace, input: Some({ ..input, work_ticks: saved.work_ticks, }), }
}
