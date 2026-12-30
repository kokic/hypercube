///|
#derive(Debug)
pub struct SmeltingRecipe {
  material : InventoryStack
  product : InventoryStack
}

///|
pub let smelting_recipes : ReadOnlyArray[SmeltingRecipe] = [
  {
    material: InventoryStack::new("sand", Block),
    product: InventoryStack::new("glass", Block),
  },
  {
    material: InventoryStack::new("clay", Block),
    product: InventoryStack::new("bricks", Block, count=2),
  },
  {
    material: InventoryStack::new(@item.SALMON, Item),
    product: InventoryStack::new(@item.COOKED_SALMON, Item),
  },
  {
    material: InventoryStack::new(@item.WHEAT, Item),
    product: InventoryStack::new(@item.BREAD, Item),
  },
]

///|
#derive(Debug)
priv struct FurnaceInput {
  recipe : SmeltingRecipe
  count : Int32
  work_ticks : Int32
}

///|
fn FurnaceInput::stack(self : FurnaceInput) -> InventoryStack {
  { ..self.recipe.material, count: self.count, }
}

///|
fn FurnaceInput::parse(
  stack : InventoryStack,
  previous : FurnaceInput?,
) -> FurnaceInput? {
  if previous is Some(input) && stack.same_item(input.recipe.material) {
    return Some({ ..input, count: stack.count, })
  }
  smelting_recipes
  .iter()
  .find_first(recipe => stack.same_item(recipe.material))
  .map(recipe => { recipe, count: stack.count, work_ticks: 0, })
}

///|
priv struct SmeltingBatch {
  input : FurnaceInput
  output : InventoryStack
}

///|
/// Reserve room for the entire yield before lighting fuel or advancing work.
fn FurnaceInventory::batch(self : FurnaceInventory) -> SmeltingBatch? {
  guard self.input is Some(input) else { None }
  let product = input.recipe.product
  guard self.output is Some(stack) else {
    return Some({ input, output: product, })
  }
  let count = stack.count + product.count
  guard stack.same_item(product) && count <= product.stack_limit() else { None }
  Some({ input, output: { ..product, count, }, })
}

///|
pub(all) enum SmeltingStatus {
  Idle
  OutputBlocked(SmeltingRecipe)
  NeedsFuel(SmeltingRecipe)
  Smelting(SmeltingRecipe)
}

///|
pub fn FurnaceInventory::status(self : FurnaceInventory) -> SmeltingStatus {
  guard self.input is Some(input) else { Idle }
  guard self.batch() is Some(_) else { OutputBlocked(input.recipe) }
  if !self.is_lit() && self.fuel is None {
    NeedsFuel(input.recipe)
  } else {
    Smelting(input.recipe)
  }
}
