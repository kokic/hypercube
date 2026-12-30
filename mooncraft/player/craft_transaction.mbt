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
pub struct CraftRecipe {
  materials : ReadOnlyArray[CraftMaterial]
  product : InventoryStack
}

///|
pub fn CraftRecipe::new(
  materials : ReadOnlyArray[CraftMaterial],
  product : InventoryStack,
) -> CraftRecipe {
  guard !materials.is_empty() else { abort("Crafting requires materials") }
  { materials, product, }
}

///|
pub enum CraftFailure {
  SurvivalOnly
  MustRespawn
  MissingMaterial(CraftMaterial, Int32)
  NotEnoughSpace(Int32)
}

///|
pub struct CraftMaterialPreview {
  material : CraftMaterial
  available : Int32
}

///|
pub struct CraftPreview {
  product : InventoryStack
  materials : FixedArray[CraftMaterialPreview]
  blocked : CraftFailure?
}

///|
priv struct CraftDraft {
  slots : FixedArray[InventoryStack?]
  amount : Int32
}

///|
priv struct CraftPlan {
  materials : FixedArray[CraftMaterialPreview]
  result : Result[CraftDraft, CraftFailure]
}

///|
fn PlayerRuntime::plan_craft(
  self : PlayerRuntime,
  recipe : CraftRecipe,
  batches : CraftBatches,
) -> CraftPlan {
  let snapshot = self.inventory.snapshot
  let slots = snapshot.slots.copy()
  let mut blocked : CraftFailure? = if !in_survival_mode(snapshot.game_mode) {
    Some(SurvivalOnly)
  } else if self.vitals.dead {
    Some(MustRespawn)
  } else {
    None
  }
  // Read the draft so two ingredients cannot spend the same stack twice.
  // Even after a shortage the preview needs the remaining ingredients.
  let materials : FixedArray[CraftMaterialPreview] = FixedArray::makei(
    recipe.materials.length(),
    i => {
      let material = recipe.materials[i]
      let supply = material.supply(slots)
      if blocked is None {
        let required = material.count() * batches.count
        if supply.available < required {
          blocked = Some(MissingMaterial(material, required - supply.available))
        } else {
          supply.take(slots, required)
        }
      }
      { material, available: supply.available, }
    },
  )
  if blocked is Some(reason) {
    return { materials, result: Err(reason), }
  }
  let amount = recipe.product.count * batches.count
  let remaining = insert_into_slots(slots, recipe.product, amount)
  guard remaining == 0 else {
    return { materials, result: Err(NotEnoughSpace(amount)), }
  }
  { materials, result: Ok({ slots, amount, }), }
}

///|
pub fn PlayerRuntime::preview_craft(
  self : PlayerRuntime,
  recipe : CraftRecipe,
) -> CraftPreview {
  let plan = self.plan_craft(recipe, single_batch)
  let blocked = match plan.result {
    Ok(_) => None
    Err(reason) => Some(reason)
  }
  { product: recipe.product, materials: plan.materials, blocked, }
}

///|
pub fn PlayerRuntime::craft(
  self : PlayerRuntime,
  recipe : CraftRecipe,
  batches~ : CraftBatches = single_batch,
) -> Result[Int32, CraftFailure] {
  match self.plan_craft(recipe, batches).result {
    Err(reason) => Err(reason)
    Ok({ slots, amount, }) => {
      self.inventory.snapshot = { ..self.inventory.snapshot, slots, }
      Ok(amount)
    }
  }
}
