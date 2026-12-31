///|
let craft_recipes : Map[String, @player.CraftRecipe] = {
  let recipes : Map[String, @player.CraftRecipe] = Map([])
  fn block(name : String, count : Int32) -> @player.InventoryStack {
    @player.InventoryStack::new(name, @item.Block, count~)
  }
  fn ingredient(name : String, count : Int32) -> @player.CraftMaterial {
    Exact(block(name, count))
  }
  fn add(
    materials : ReadOnlyArray[@player.CraftMaterial],
    product : @player.InventoryStack,
  ) {
    recipes[product.target.name()] = @player.CraftRecipe::new(materials, product)
  }
  for family in @block.wood_families {
    add([ingredient(family.log, 1)], block(family.planks, 3))
  }
  add([ingredient("oak_leaves", 4)], block("oak_sapling", 1))
  add([ingredient("classic.spruce_leaves", 4)], block("classic.spruce_sapling", 1))
  add(
    [ingredient("classic.dark_oak_leaves", 4)],
    block("classic.dark_oak_sapling", 1),
  )
  add([AnyPlanks(1)], block("torch", 2))
  add(
    [ingredient("torch", 1), ingredient("classic.iron_ore", 1)],
    block("lantern", 1),
  )
  add([AnyPlanks(6)], block("barrel", 1))
  add([ingredient("stone", 8)], block("furnace", 1))
  add([ingredient("glass", 6)], block("glass_pane", 16))
  add([AnyPlanks(3)], block("ladder", 3))
  add([AnyPlanks(5)], block("camp_cot", 1))
  for kind in @block.waymarks {
    let material = match kind {
      Mine => ingredient("stone", 1)
      Farm => AnyLeaves(1)
      Dock => ingredient("sand", 1)
    }
    add([AnyPlanks(2), material], block(kind.name(), 1))
  }
  add([AnyPlanks(6)], @player.InventoryStack::new(@item.SKIFF, @item.Item))
  add(
    [AnyPlanks(3), AnyLeaves(2)],
    @player.InventoryStack::new(@item.FISHING_ROD, @item.Item),
  )
  add(
    [AnyPlanks(1), ingredient("classic.iron_ore", 1)],
    @player.InventoryStack::new(@item.CAMP_COMPASS, @item.Item),
  )
  add(
    [AnyPlanks(1), AnyLeaves(2)],
    @player.InventoryStack::new(@item.FIELD_MAP, @item.Item),
  )
  add(
    [ingredient("classic.iron_ore", 1)],
    @player.InventoryStack::new("iron_shovel", @item.Item),
  )
  add(
    [ingredient("classic.iron_ore", 2)],
    @player.InventoryStack::new("iron_pickaxe", @item.Item),
  )
  add(
    [ingredient("classic.iron_ore", 2)],
    @player.InventoryStack::new("iron_axe", @item.Item),
  )
  add(
    [AnyPlanks(1), ingredient("classic.iron_ore", 2)],
    @player.InventoryStack::new(@item.IRON_SWORD, @item.Item),
  )
  add(
    [AnyPlanks(2), AnyLeaves(3)],
    @player.InventoryStack::new(@item.SHORTBOW, @item.Item),
  )
  add(
    [AnyPlanks(1), ingredient("stone", 1)],
    @player.InventoryStack::new(@item.ARROW, @item.Item, count=8),
  )
  add(
    [
      Exact(@player.InventoryStack::new(@item.ROCKSHELL_PLATE, @item.Item)),
      AnyPlanks(1),
    ],
    @player.InventoryStack::new(@item.ROCKSHELL_SHIELD, @item.Item),
  )
  add(
    [ingredient("classic.iron_ore", 2)],
    @player.InventoryStack::new("bucket", @item.Item),
  )
  add([AnyGrass(2)], block("berry_shoot", 1))
  add([AnyGrass(2)], @player.InventoryStack::new(@item.WHEAT_SEEDS, @item.Item))
  add([ingredient("stone", 1)], block("cobblestone", 1))
  add([ingredient("dirt", 3)], block("clay", 1))
  add([ingredient("clay", 1)], block("bricks", 1))
  add([ingredient("sand", 3)], block("sandstone", 2))
  add([ingredient("sandstone", 1)], block("sandstone_smooth", 1))
  add([ingredient("sandstone", 1)], block("sandstone_carved", 1))
  for family in @block.wood_families {
    add([ingredient(family.planks, 3)], block(family.stairs, 4))
    add([ingredient(family.planks, 2)], block(family.fence, 3))
    add([ingredient(family.planks, 3)], block(family.fence_gate, 1))
    add([ingredient(family.planks, 2)], block(family.trapdoor, 1))
    add([ingredient(family.planks, 4)], block(family.door, 1))
  }
  for family in @block.slab_families {
    let materials : ReadOnlyArray[@player.CraftMaterial] = [
      ingredient(family.source.name, 1),
    ]
    add(materials, block(family.horizontal, 2))
    add(materials, block(family.vertical, 2))
  }
  recipes
}

///|
pub fn inventory_crafts(
  player : @player.PlayerRuntime,
) -> Iter[@player.CraftPreview] {
  guard player.inventory_snapshot().inventory_open else { Iter::empty() }
  craft_recipes.values().map(recipe => player.preview_craft(recipe))
}

///|
pub fn craft_from_inventory(
  player : @player.PlayerRuntime,
  output : String,
  quantity : @player.CraftQuantity,
) -> Unit {
  guard player.inventory_snapshot().inventory_open &&
    craft_recipes.get(output) is Some(recipe) else {
    return
  }
  ignore(player.craft(recipe, quantity))
}
