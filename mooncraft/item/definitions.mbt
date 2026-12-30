///|
pub let items : Array[Item] = [
  Item::create("iron_shovel", "item/iron_shovel", profile=shovel_profile),
  ..bucket_items(),
  Item::create("apple", "item/apple", profile=apple_profile, stackable=true),
  Item::create(
    "sweet_berries",
    "item/sweet_berries",
    profile={
      ..generic_profile,
      food: Some({ nutrition: 2.0, saturation: 1.0, }),
    },
    stackable=true,
  ),
  Item::create(
    "iron_pickaxe",
    "item/iron_pickaxe",
    profile=mining_profile(Pickaxe),
  ),
  Item::create("iron_axe", "item/iron_axe", profile=mining_profile(Axe)),
  Item::create(CAMP_COMPASS, compass_frames[0]),
  Item::create(FISHING_ROD, "item/" + FISHING_ROD, profile={
    ..generic_profile,
    include_liquid: true,
  }),
  Item::create(
    SALMON,
    "item/" + SALMON,
    profile={
      ..generic_profile,
      food: Some({ nutrition: 3.0, saturation: 2.0, }),
    },
    stackable=true,
  ),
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
