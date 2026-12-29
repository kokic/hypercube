///|
pub let items : Array[Item] = [
  Item::create(
    "iron_shovel",
    "item/iron_shovel",
    profile=shovel_profile,
    grip=DiagonalTool,
  ),
  ..bucket_items(),
  Item::create("apple", "item/apple", profile=apple_profile, stackable=true),
]
