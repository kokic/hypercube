///|
pub struct CraftBatches {
  count : Int32
}

///|
pub fn CraftBatches::parse(token : StringView?) -> CraftBatches raise {
  let count = match token {
    None => 1
    Some(value) => @schema.clamp_int(value, 1, HOTBAR_STACK_LIMIT)
  }
  { count, }
}

///|
pub enum CraftResult {
  SurvivalOnly
  MustRespawn
  MissingMaterial(Int32)
  NotEnoughSpace(Int32)
  Crafted(Int32)
}

///|
/// The material and product stacks describe one batch.
pub fn PlayerRuntime::craft(
  self : PlayerRuntime,
  material : HotbarSlot,
  product : HotbarSlot,
  batches : CraftBatches,
) -> CraftResult {
  let inventory = self.inventory
  let snapshot = inventory.snapshot
  guard in_survival_mode(snapshot.game_mode) else { return SurvivalOnly }
  guard !self.vitals.dead else { return MustRespawn }
  let slots = snapshot.hotbar_slots.copy()
  let required = material.count * batches.count
  let missing = take_craft_material(slots, material, required)
  guard missing == 0 else { return MissingMaterial(missing) }
  let amount = product.count * batches.count
  guard insert_into_slots(slots, product, amount) == 0 else {
    return NotEnoughSpace(amount)
  }
  inventory.snapshot = { ..snapshot, hotbar_slots: slots, }
  Crafted(amount)
}
