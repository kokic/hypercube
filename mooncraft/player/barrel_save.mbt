///|
#derive(ToJson, FromJson)
priv struct SavedBarrelSlot {
  slot : Int32
  stack : InventoryStack
}

///|
#derive(ToJson, FromJson)
priv struct SavedBarrel {
  x : Int32
  y : Int32
  z : Int32
  slots : Array[SavedBarrelSlot]
}

///|
pub impl ToJson for BarrelInventory with fn to_json(self) {
  let slots : Array[SavedBarrelSlot] = []
  for slot, entry in self.slots() {
    if entry is Some(stack) {
      slots.push({ slot, stack, })
    }
  }
  let { x, y, z } = self.pos
  ToJson::to_json(SavedBarrel::{ x, y, z, slots, })
}

///|
pub impl FromJson for BarrelInventory with fn from_json(json, path) {
  let saved : SavedBarrel = FromJson::from_json(json, path)
  let slots : FixedArray[InventoryStack?] = FixedArray::make(
    BARREL_SLOT_COUNT, None,
  )
  for i, entry in saved.slots {
    guard BarrelIndex::parse(entry.slot) is Some(index) &&
      slots[index.value] is None else {
      raise path.add_key("slots").add_index(i).error("Invalid or repeated barrel slot")
    }
    slots[index.value] = Some(entry.stack)
  }
  let pos = @schema.BlockPos(saved.x, saved.y, saved.z)
  guard BarrelInventory::parse(pos, slots[:]) is Some(barrel) else {
    raise path.error("Expected a non-empty barrel")
  }
  barrel
}
