///|
pub struct CraftBatches {
  count : Int32
}

///|
pub let single_batch : CraftBatches = { count: 1, }

///|
pub(all) enum CraftQuantity {
  Batches(CraftBatches)
  Maximum
}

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
  for material in materials {
    let count = material.count()
    guard count > 0 && count <= STACK_LIMIT else {
      abort("Invalid ingredient count")
    }
  }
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
pub enum CraftAvailability {
  Ready(Int32)
  MaximumOnly(Int32)
  Blocked(CraftFailure)
}

///|
pub struct CraftPreview {
  product : InventoryStack
  materials : FixedArray[CraftMaterialPreview]
  availability : CraftAvailability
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
  let remaining = insert_into_slots(slots.mut_view(), recipe.product, amount)
  guard remaining == 0 else {
    return { materials, result: Err(NotEnoughSpace(amount)), }
  }
  { materials, result: Ok({ slots, amount, }), }
}

///|
fn PlayerRuntime::plan_maximum(
  self : PlayerRuntime,
  recipe : CraftRecipe,
  single : CraftPlan,
) -> Result[CraftDraft, CraftFailure] {
  match single.result {
    Err(NotEnoughSpace(_)) | Ok(_) => ()
    Err(_) => return single.result
  }
  let limit = single.materials.fold(init=STACK_LIMIT, (limit, entry) => {
    limit.min(entry.available / entry.material.count())
  })
  // Consuming a whole stack frees a slot, so a larger order can fit even
  // when a smaller one cannot. Only commit the largest complete draft.
  for count = limit; count > 1; count = count - 1 {
    let candidate = self.plan_craft(recipe, { count, })
    if candidate.result is Ok(_) {
      return candidate.result
    }
  }
  single.result
}

///|
pub fn PlayerRuntime::preview_craft(
  self : PlayerRuntime,
  recipe : CraftRecipe,
) -> CraftPreview {
  let single = self.plan_craft(recipe, single_batch)
  let availability : CraftAvailability = match self.plan_maximum(recipe, single) {
    Ok(draft) if single.result is Ok(_) => Ready(draft.amount)
    Ok(draft) => MaximumOnly(draft.amount)
    Err(reason) => Blocked(reason)
  }
  { product: recipe.product, materials: single.materials, availability, }
}

///|
pub fn PlayerRuntime::craft(
  self : PlayerRuntime,
  recipe : CraftRecipe,
  quantity : CraftQuantity,
) -> Result[Int32, CraftFailure] {
  let result = match quantity {
    Batches(batches) => self.plan_craft(recipe, batches).result
    Maximum => self.plan_maximum(recipe, self.plan_craft(recipe, single_batch))
  }
  match result {
    Err(reason) => Err(reason)
    Ok({ slots, amount, }) => {
      self.inventory.snapshot = { ..self.inventory.snapshot, slots, }
      Ok(amount)
    }
  }
}
