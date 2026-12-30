///|
priv struct CraftRecipe {
  material : @player.CraftMaterial
  product : @player.InventoryStack
}

///|
let craft_recipes : Map[String, CraftRecipe] = {
  let recipes : Map[String, CraftRecipe] = Map([])
  fn block(name : String, count : Int32) -> @player.InventoryStack {
    @player.InventoryStack::new(name, @item.Block, count~)
  }
  fn ingredient(name : String, count : Int32) -> @player.CraftMaterial {
    Exact(block(name, count))
  }
  fn add(material : @player.CraftMaterial, product : @player.InventoryStack) {
    recipes[product.target.name()] = { material, product, }
  }
  add(AnyLog, block("oak_planks", 3))
  add(ingredient("oak_leaves", 4), block("oak_sapling", 1))
  add(ingredient("oak_planks", 1), block("torch", 2))
  add(ingredient("oak_planks", 6), block("barrel", 1))
  add(ingredient("stone", 8), block("furnace", 1))
  add(ingredient("oak_planks", 3), block("oak_fence_gate", 1))
  add(ingredient("oak_planks", 4), block("oak_door", 1))
  add(
    ingredient("classic.iron_ore", 1),
    @player.InventoryStack::new("iron_shovel", @item.Item),
  )
  add(
    ingredient("classic.iron_ore", 2),
    @player.InventoryStack::new("iron_pickaxe", @item.Item),
  )
  add(
    ingredient("classic.iron_ore", 2),
    @player.InventoryStack::new("bucket", @item.Item),
  )
  add(AnyGrass, block("berry_shoot", 1))
  add(ingredient("stone", 1), block("cobblestone", 1))
  add(ingredient("dirt", 3), block("clay", 1))
  add(ingredient("clay", 1), block("bricks", 1))
  add(ingredient("sand", 3), block("sandstone", 2))
  add(ingredient("sandstone", 1), block("sandstone_smooth", 1))
  add(ingredient("sandstone", 1), block("sandstone_carved", 1))
  for
    (source, stem) in [
      ("stone", "stone"),
      ("deepslate", "deepslate"),
      ("oak_planks", "oak"),
      ("cobblestone", "cobblestone"),
      ("bricks", "brick"),
      ("sandstone", "sandstone"),
      ("sandstone_smooth", "smooth_sandstone"),
      ("sandstone_carved", "cut_sandstone"),
    ] {
    let material = ingredient(source, 1)
    add(material, block("\{stem}_slab", 2))
    add(material, block("\{stem}_vertical_slab", 2))
  }
  recipes
}

///|
pub fn inventory_crafts(
  player : @player.PlayerRuntime,
) -> Iter[@player.CraftPreview] {
  guard player.inventory_snapshot().inventory_open else { Iter::empty() }
  craft_recipes
  .values()
  .map(recipe => player.preview_craft(recipe.material, recipe.product))
}

///|
pub fn craft_from_inventory(
  player : @player.PlayerRuntime,
  output : String,
) -> Unit {
  guard player.inventory_snapshot().inventory_open &&
    craft_recipes.get(output) is Some(recipe) else {
    return
  }
  ignore(player.craft(recipe.material, recipe.product))
}
