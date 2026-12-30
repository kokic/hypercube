///|
/// Resolve a wet spell at the player's feet. The snow line is measured at
/// the supporting block, but open water fills to sea level above the bed.
fn World::local_precipitation(
  self : World,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Weather {
  guard self.is_column_generated(wx >> SHIFT_X, wz >> SHIFT_Z) else { Clear }
  let column = terrain_column(self, wx, wz)
  guard !(column.surface_biome is @biome.Desert) else { Clear }
  let surface_y = (wy - 1).max(self.sea_level())
  if freezes_surface_water(column.sample) ||
    !below_snow_line(self, column, surface_y) {
    Snow
  } else {
    Rain
  }
}
