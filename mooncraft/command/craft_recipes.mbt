///|
priv struct CraftRecipe {
  material : @player.HotbarSlot
  product : @player.HotbarSlot
}

///|
let craft_recipes : Map[String, CraftRecipe] = {
  let recipes : Map[String, CraftRecipe] = Map([])
  fn slot(name : String, count : Int32) -> @player.HotbarSlot {
    let block = @block.lookup_by_name(name).unwrap()
    @player.HotbarSlot::new(block.name, block.category.tag(), count~)
  }
  fn add(source : String, cost : Int32, output : String, amount : Int32) {
    let product = slot(output, amount)
    recipes[product.name] = { material: slot(source, cost), product, }
  }
  add("classic.oak_log", 1, "oak_planks", 3)
  add("stone", 1, "cobblestone", 1)
  add("dirt", 3, "clay", 1)
  add("clay", 1, "bricks", 1)
  add("sand", 3, "sandstone", 2)
  add("sandstone", 1, "sandstone_smooth", 1)
  add("sandstone", 1, "sandstone_carved", 1)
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
    add(source, 1, "\{stem}_slab", 2)
    add(source, 1, "\{stem}_vertical_slab", 2)
  }
  recipes
}
