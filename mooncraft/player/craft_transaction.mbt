///|
pub struct CraftBatches {
  count : Int32
}

///|
let single_batch : CraftBatches = { count: 1, }

///|
pub fn CraftBatches::parse(token : StringView?) -> CraftBatches raise {
  match token {
    None => single_batch
    Some(value) => { count: @schema.clamp_int(value, 1, STACK_LIMIT), }
  }
}

///|
pub enum CraftFailure {
  SurvivalOnly
  MustRespawn
  MissingMaterial(Int32)
  NotEnoughSpace(Int32)
}

///|
pub struct CraftPreview {
  material : CraftMaterial
  product : InventoryStack
  available : Int32
  blocked : CraftFailure?
}

///|
priv struct CraftDraft {
  slots : FixedArray[InventoryStack?]
  amount : Int32
}

///|
priv struct CraftPlan {
  available : Int32
  result : Result[CraftDraft, CraftFailure]
}

///|
fn PlayerRuntime::plan_craft(
  self : PlayerRuntime,
  material : CraftMaterial,
  product : InventoryStack,
  batches : CraftBatches,
) -> CraftPlan {
  let snapshot = self.inventory.snapshot
  let supply = material.supply(snapshot.slots)
  fn draft() -> Result[CraftDraft, CraftFailure] {
    guard in_survival_mode(snapshot.game_mode) else { Err(SurvivalOnly) }
    guard !self.vitals.dead else { Err(MustRespawn) }
    let required = material.count() * batches.count
    guard supply.available >= required else {
      Err(MissingMaterial(required - supply.available))
    }
    let slots = snapshot.slots.copy()
    supply.take(slots, required)
    let amount = product.count * batches.count
    guard insert_into_slots(slots, product, amount) == 0 else {
      Err(NotEnoughSpace(amount))
    }
    Ok({ slots, amount, })
  }
  { available: supply.available, result: draft(), }
}

///|
pub fn PlayerRuntime::preview_craft(
  self : PlayerRuntime,
  material : CraftMaterial,
  product : InventoryStack,
) -> CraftPreview {
  let plan = self.plan_craft(material, product, single_batch)
  let blocked = match plan.result {
    Ok(_) => None
    Err(reason) => Some(reason)
  }
  { material, product, available: plan.available, blocked, }
}

///|
pub fn PlayerRuntime::craft(
  self : PlayerRuntime,
  material : CraftMaterial,
  product : InventoryStack,
  batches~ : CraftBatches = single_batch,
) -> Result[Int32, CraftFailure] {
  match self.plan_craft(material, product, batches).result {
    Err(reason) => Err(reason)
    Ok({ slots, amount, }) => {
      self.inventory.snapshot = { ..self.inventory.snapshot, slots, }
      Ok(amount)
    }
  }
}
