///|
fn ore_field(
  noise : @util.PerlinNoise,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Double {
  noise
  .gen3d(
    wx.to_double() * 0.113 + 13.0,
    wy.to_double() * 0.127 - 7.0,
    wz.to_double() * 0.109 + 29.0,
  )
  .abs()
}

///|
/// Ore layers follow the terrain field, but vein widths stay in world blocks.
pub fn pick_stone_ore(
  noise : @util.PerlinNoise,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  field_y~ : Double,
  is_mountains : Bool,
  stone : UInt32,
  coal_ore : UInt32,
  iron_ore : UInt32,
  gold_ore : UInt32,
  redstone_ore : UInt32,
  diamond_ore : UInt32,
  lapis_ore : UInt32,
  emerald_ore : UInt32,
) -> UInt32 {
  guard field_y <= 28.0 else { return stone }
  // Partition one coherent field into rarity bands instead of sampling a
  // separate 3D noise field for every eligible ore at every solid block.
  let sample = ore_field(noise, wx, wy, wz)
  if is_mountains && field_y >= 4.0 && sample > 0.82 {
    return emerald_ore
  }
  if field_y <= -18.0 && sample > 0.78 {
    return diamond_ore
  }
  if field_y <= -12.0 && sample > 0.74 {
    return redstone_ore
  }
  if field_y <= -8.0 && sample > 0.71 {
    return lapis_ore
  }
  if field_y <= -4.0 && sample > 0.68 {
    return gold_ore
  }
  if field_y <= 12.0 && sample > 0.65 {
    return iron_ore
  }
  if sample > 0.62 {
    return coal_ore
  }
  stone
}
