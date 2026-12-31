///|
fn Item::food(name : @schema.UniqueID, food : Food) -> Item {
  Item::create(
    name,
    "item/" + name,
    profile={ ..generic_profile, food: Some(food), },
    stackable=true,
  )
}

///|
pub const IRON_SWORD : @schema.UniqueID = "iron_sword"

///|
pub let items : Array[Item] = [
  Item::create("iron_shovel", "item/iron_shovel", profile=shovel_profile),
  ..bucket_items(),
  Item::food("apple", { nutrition: 4.0, saturation: 2.4, }),
  Item::food("sweet_berries", { nutrition: 2.0, saturation: 1.0, }),
  Item::create(
    "iron_pickaxe",
    "item/iron_pickaxe",
    profile=mining_profile(Pickaxe),
  ),
  Item::create("iron_axe", "item/iron_axe", profile=mining_profile(Axe)),
  Item::create(CAMP_COMPASS, compass_frames[0]),
  Item::create(FIELD_MAP, "item/" + FIELD_MAP),
  Item::create(FISHING_ROD, "item/" + FISHING_ROD, profile={
    ..generic_profile,
    include_liquid: true,
  }),
  Item::food(SALMON, { nutrition: 3.0, saturation: 2.0, }),
  Item::food(COOKED_SALMON, { nutrition: 6.0, saturation: 4.0, }),
  Item::create(SKIFF, "item/" + SKIFF, profile={
    ..generic_profile,
    include_liquid: true,
  }),
  Item::create(
    WHEAT_SEEDS,
    "item/" + WHEAT_SEEDS,
    profile=wheat_seeds_profile,
    stackable=true,
  ),
  Item::create(WHEAT, "item/" + WHEAT, stackable=true),
  Item::food(BREAD, { nutrition: 5.0, saturation: 4.0, }),
  Item::create(IRON_SWORD, "item/" + IRON_SWORD, profile={
    ..generic_profile,
    melee_damage: 2,
  }),
  Item::create(ROCKSHELL_PLATE, "item/" + ROCKSHELL_PLATE, stackable=true),
  Item::create(ROCKSHELL_SHIELD, "item/" + ROCKSHELL_SHIELD),
  Item::create(SHORTBOW, "item/" + SHORTBOW),
  Item::create(ARROW, "item/" + ARROW, stackable=true),
]

///|
pub let sprite_textures : ReadOnlyArray[String] = ReadOnlyArray::from_iter(
  items.iter().flat_map(item => {
    match item.name {
      CAMP_COMPASS => compass_frames.iter()
      FISHING_ROD => [item.texture, CAST_ROD_TEXTURE].iter()
      _ => Iter::singleton(item.texture)
    }
  }),
)
