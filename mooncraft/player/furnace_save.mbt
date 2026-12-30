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
    work_ticks: self.work_ticks,
  })
}

///|
pub impl FromJson for FurnaceInventory with fn from_json(json, path) {
  let saved : SavedFurnace = FromJson::from_json(json, path)
  let pos = @schema.BlockPos(saved.x, saved.y, saved.z)
  guard saved.slots is [input, fuel, output] &&
    FurnaceInventory::empty(pos).with_slot(Input, input) is Some(loaded) &&
    loaded.with_slot(Fuel, fuel) is Some(fueled) &&
    fueled.with_slot(Output, output) is Some(furnace) else {
    raise path.add_key("slots").error("Invalid furnace contents")
  }
  // Ignition always spends at least one tick before publishing a snapshot.
  guard saved.burn_ticks >= 0 && saved.burn_ticks < LOG_BURN_TICKS else {
    raise path.add_key("burn_ticks").error("Invalid remaining furnace heat")
  }
  guard saved.work_ticks >= 0 &&
    saved.work_ticks < SMELT_TICKS &&
    (saved.work_ticks == 0 || furnace.processable_input() is Some(_)) else {
    raise path.add_key("work_ticks").error("Invalid furnace progress")
  }
  let restored = {
    ..furnace,
    burn_ticks: saved.burn_ticks,
    work_ticks: saved.work_ticks,
  }
  guard !restored.is_empty() else {
    raise path.error("Expected a non-empty furnace")
  }
  restored
}
