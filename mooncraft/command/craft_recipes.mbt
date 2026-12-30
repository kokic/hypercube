///|
priv struct CraftRecipe {
  material : @player.InventoryStack
  product : @player.InventoryStack
}

///|
let craft_recipes : Map[String, CraftRecipe] = {
  let recipes : Map[String, CraftRecipe] = Map([])
  fn block(name : String, count : Int32) -> @player.InventoryStack {
    @player.InventoryStack::new(name, @item.Block, count~)
  }
  fn add(material : @player.InventoryStack, product : @player.InventoryStack) {
    recipes[product.target.name()] = { material, product, }
  }
  add(block("classic.oak_log", 1), block("oak_planks", 3))
  add(
    block("classic.iron_ore", 1),
    @player.InventoryStack::new("iron_shovel", @item.Item),
  )
  add(
    block("classic.iron_ore", 2),
    @player.InventoryStack::new("bucket", @item.Item),
  )
  add(block("stone", 1), block("cobblestone", 1))
  add(block("dirt", 3), block("clay", 1))
  add(block("clay", 1), block("bricks", 1))
  add(block("sand", 3), block("sandstone", 2))
  add(block("sandstone", 1), block("sandstone_smooth", 1))
  add(block("sandstone", 1), block("sandstone_carved", 1))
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
    let material = block(source, 1)
    add(material, block("\{stem}_slab", 2))
    add(material, block("\{stem}_vertical_slab", 2))
  }
  recipes
}
