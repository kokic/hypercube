///|
priv struct TerrainColumn {
  wx : Int32
  wz : Int32
  sample : @biome.BiomeSample
  surface_biome : @biome.Biome
  surface_field_y : Int32
  surface : Int32
}

///|
/// Sample the same climate coordinates used by this world's terrain generator.
pub fn World::climate_sample(
  self : World,
  wx : Int32,
  wz : Int32,
) -> @biome.BiomeSample {
  match self.kind {
    Infinite | Finite =>
      self.terrain_noise.sample_climate(
        self.terrain_field_x(wx),
        self.terrain_field_z(wz),
      )
    _ => @biome.sample(self.noise, wx, wz)
  }
}

///|
fn terrain_column(world : World, wx : Int32, wz : Int32) -> TerrainColumn {
  let sample = world.climate_sample(wx, wz)
  let shape = TerrainShape::from_climate(sample)
  let field_y = preliminary_surface_field_y(shape, world)
  let surface_field_y = field_y.round().to_int()
  {
    wx,
    wz,
    sample,
    surface_biome: terrain_surface_biome(sample, surface_field_y),
    surface_field_y,
    surface: world.terrain_wy_at_field_y(field_y).round().to_int(),
  }
}

///|
/// Surface biome used by this world's terrain palette and vegetation.
pub fn World::biome_at(self : World, wx : Int32, wz : Int32) -> @biome.Biome {
  match self.kind {
    Infinite | Finite => terrain_column(self, wx, wz).surface_biome
    _ => @biome.biome_from_sample(self.climate_sample(wx, wz))
  }
}
