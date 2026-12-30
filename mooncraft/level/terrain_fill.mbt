///|
/// Bottom layer Y (bedrock) for Infinite and Finite worlds.
pub const TERRAIN_MIN_Y : Int32 = WORLD_MIN_Y

///|
const DENSITY_SAMPLE_STEP : Int32 = 4

///|
/// Tree anchors stop below high mountain peaks; canopies may extend above it.
const TREE_LINE : Int32 = 144

///|
priv enum AboveGround {
  Exposed
  Cactus(Int32)
  Flooded(SurfaceWater)
}

///|
priv struct TerrainColumnSample {
  terrain : TerrainColumn
  dirt_depth : Int32
  sand_depth : Int32
  clay_depth : Int32
  top_solid_wy : Int32
  above_ground : AboveGround
  densities : Array[Double]
  fluids : Array[TerrainFluid]
}

///|
priv struct TerrainBlockPalette {
  bedrock : UInt32
  stone : UInt32
  deepslate : UInt32
  grass : UInt32
  snow : UInt32
  gravel : UInt32
  clay : UInt32
  ice : UInt32
  dirt : UInt32
  sand : UInt32
  cactus : UInt32
  sandstone : UInt32
  water : UInt32
  lava : UInt32
  coal_ore : UInt32
  iron_ore : UInt32
  gold_ore : UInt32
  redstone_ore : UInt32
  diamond_ore : UInt32
  lapis_ore : UInt32
  emerald_ore : UInt32
}

///|
fn TerrainBlockPalette::new() -> TerrainBlockPalette {
  {
    bedrock: @block.lookup_by_name("bedrock").unwrap().internal_id(),
    stone: @block.lookup_by_name("stone").unwrap().internal_id(),
    deepslate: @block.lookup_by_name("deepslate").unwrap().internal_id(),
    grass: @block.lookup_by_name("grass").unwrap().internal_id(),
    snow: @block.lookup_by_name("classic.snow").unwrap().internal_id(),
    gravel: @block.lookup_by_name("classic.gravel").unwrap().internal_id(),
    clay: @block.lookup_by_name("clay").unwrap().internal_id(),
    ice: @block.lookup_by_name("classic.ice").unwrap().internal_id(),
    dirt: @block.lookup_by_name("dirt").unwrap().internal_id(),
    sand: @block.lookup_by_name("sand").unwrap().internal_id(),
    cactus: @block.lookup_by_name("cactus").unwrap().internal_id(),
    sandstone: @block.lookup_by_name("sandstone").unwrap().internal_id(),
    water: @block.lookup_by_name("water").unwrap().internal_id(),
    lava: @block.lookup_by_name("lava").unwrap().internal_id(),
    coal_ore: @block.lookup_by_name("classic.coal_ore").unwrap().internal_id(),
    iron_ore: @block.lookup_by_name("classic.iron_ore").unwrap().internal_id(),
    gold_ore: @block.lookup_by_name("classic.gold_ore").unwrap().internal_id(),
    redstone_ore: @block.lookup_by_name("classic.redstone_ore")
    .unwrap()
    .internal_id(),
    diamond_ore: @block.lookup_by_name("classic.diamond_ore")
    .unwrap()
    .internal_id(),
    lapis_ore: @block.lookup_by_name("classic.lapis_ore").unwrap().internal_id(),
    emerald_ore: @block.lookup_by_name("classic.emerald_ore")
    .unwrap()
    .internal_id(),
  }
}

///|
fn sample_chamber_densities(
  world : World,
  terrain : TerrainColumn,
) -> Array[Double] {
  let min_y = world.min_y()
  let max_y = world.max_y()
  let height = max_y - min_y + 1
  let densities = Array::make(height, -1.0)
  let shape = TerrainShape::at_column(world, terrain)
  let mut lower_y = min_y
  let mut lower_density = terrain_shape_density(world, terrain, lower_y, shape)
  while lower_y < max_y {
    let candidate_y = lower_y + DENSITY_SAMPLE_STEP
    let upper_y = if candidate_y < max_y { candidate_y } else { max_y }
    let upper_density = terrain_shape_density(world, terrain, upper_y, shape)
    let span = (upper_y - lower_y).to_double()
    for wy in lower_y..<upper_y {
      let t = (wy - lower_y).to_double() / span
      densities[wy - min_y] = density_between_knots(
        lower_density, upper_density, t,
      )
    }
    lower_y = upper_y
    lower_density = upper_density
  }
  densities[max_y - min_y] = lower_density
  densities[0] = 1.0
  densities[1] = 1.0
  let rock_top = highest_solid_y(world, densities)
  carve_chambers(world, terrain, rock_top, densities)
  densities
}

///|
fn highest_solid_y(world : World, densities : Array[Double]) -> Int32 {
  for wy = world.max_y(); wy > world.min_y(); wy = wy - 1 {
    guard densities[wy - world.min_y()] > 0.0 else { continue }
    return wy
  }
  world.min_y()
}

///|
/// Height-only queries need the tunnel geometry only where a broad chamber
/// has already removed the rock that normally protects the column top.
fn carved_surface_y(world : World, column : TerrainColumn) -> Int32 {
  let densities = sample_chamber_densities(world, column)
  let top = highest_solid_y(world, densities)
  guard top <= tunnel_roof_at(world, column) else { top }
  TunnelField::new(world).carve(column, densities)
  highest_solid_y(world, densities)
}

///|
fn TerrainColumnSample::density_at(
  self : TerrainColumnSample,
  wy : Int32,
) -> Double {
  self.densities[wy - TERRAIN_MIN_Y]
}

///|
fn TerrainColumnSample::fluid_at(
  self : TerrainColumnSample,
  wy : Int32,
) -> TerrainFluid {
  self.fluids[wy - TERRAIN_MIN_Y]
}

///|
fn noise01(value : Double) -> Double {
  @util.clamp01((value + 1.0) * 0.5)
}

///|
fn is_terrain_bedrock(
  world : World,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Bool {
  let layer = wy - world.min_y()
  guard layer >= 0 && layer < 5 else { false }
  guard layer > 0 else { true }
  let coordinate_seed = wx * 73428767 +
    wy * 42317861 +
    wz * 912931 +
    world.seed.reinterpret_as_int()
  noise01(@util.Noise::fast(coordinate_seed)) < (5 - layer).to_double() / 5.0
}

///|
/// Prepare all terrain state shared by the vertical chunks at one XZ block
/// coordinate. This is the canonical noise/density cache for column generation.
fn prepare_terrain_column(
  tunnels : TunnelField,
  wx : Int32,
  wz : Int32,
) -> TerrainColumnSample {
  let world = tunnels.world
  let terrain = terrain_column(world, wx, wz)
  let densities = sample_chamber_densities(world, terrain)
  tunnels.carve(terrain, densities)
  let min_y = world.min_y()
  let top_solid_wy = highest_solid_y(world, densities)
  let water = surface_water(world, terrain, top_solid_wy)
  let fluids : Array[TerrainFluid] = []
  for wy in min_y..<top_solid_wy {
    let density = densities[wy - min_y]
    fluids.push(
      if density <= 0.0 {
        aquifer_fluid_at(world, terrain, wy, top_solid_wy)
      } else {
        Air
      },
    )
  }
  {
    terrain,
    dirt_depth: surface_dirt_depth(world, wx, wz),
    sand_depth: desert_sand_depth(world, wx, wz),
    clay_depth: shore_clay_depth(world, terrain, top_solid_wy, water),
    top_solid_wy,
    above_ground: match water {
      Some(water) => Flooded(water)
      None => {
        let height = desert_cactus_height(world, terrain, top_solid_wy)
        if height > 0 {
          Cactus(top_solid_wy + height)
        } else {
          Exposed
        }
      }
    },
    densities,
    fluids,
  }
}

///|
fn below_snow_line(world : World, column : TerrainColumn, wy : Int32) -> Bool {
  wy.to_double() <
  world.terrain_wy_at_field_y(140.0 + column.sample.temperature * 40.0)
}

///|
/// Desert vegetation shares one anchor per cell. Reserve the existing tree
/// anchors, and sample the rest once per column, independent of chunk order.
fn desert_cactus_height(
  world : World,
  column : TerrainColumn,
  top : Int32,
) -> Int32 {
  guard column.surface_biome is (@biome.Desert | @biome.DesertLakes) else { 0 }
  guard below_snow_line(world, column, top) else { 0 }
  let params = desert_lakes_tree_params
  guard vegetation_density_at_anchor(world.noise, column.wx, column.wz, params)
    is Some(density) &&
    density <= params.threshold else {
    0
  }
  let height = @feature.cactus_height(world.seed, column.wx, top, column.wz)
  if top + height <= world.max_y() {
    height
  } else {
    0
  }
}

///|
fn sandy_surface(biome : @biome.Biome) -> Bool {
  match biome {
    @biome.Ocean
    | @biome.DeepOcean
    | @biome.Desert
    | @biome.DesertLakes
    | @biome.Beach => true
    _ => false
  }
}

///|
fn top_surface_block(
  world : World,
  column : TerrainColumnSample,
  palette : TerrainBlockPalette,
) -> UInt32 {
  let biome = column.terrain.surface_biome
  if column.above_ground is Flooded(_) {
    return if sandy_surface(biome) { palette.sand } else { palette.gravel }
  }
  guard below_snow_line(world, column.terrain, column.top_solid_wy) else {
    palette.snow
  }
  if sandy_surface(biome) {
    palette.sand
  } else if biome is @biome.Mountains {
    palette.stone
  } else {
    palette.grass
  }
}

///|
/// The block for a fluid cell: air above the aquifer, water or lava below.
fn fluid_block(fluid : TerrainFluid, palette : TerrainBlockPalette) -> UInt32 {
  match fluid {
    Air => @schema.AIR_ID
    Water => palette.water
    Lava => palette.lava
  }
}

///|
/// Rock block for a solid below-surface cell: deepslate below the world's
/// deepslate level, ore by layered noise bands above.
fn underground_rock(
  world : World,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  biome : @biome.Biome,
  palette : TerrainBlockPalette,
) -> UInt32 {
  let rock = if wy < world.deepslate_level() {
    palette.deepslate
  } else {
    palette.stone
  }
  @feature.pick_stone_ore(
    world.noise,
    wx,
    wy,
    wz,
    biome is @biome.Mountains || biome is @biome.WindsweptHills,
    rock,
    palette.coal_ore,
    palette.iron_ore,
    palette.gold_ore,
    palette.redstone_ore,
    palette.diamond_ore,
    palette.lapis_ore,
    palette.emerald_ore,
  )
}

///|
fn fill_terrain_block(
  world : World,
  chunk : Chunk,
  rx : Int32,
  ry : Int32,
  rz : Int32,
  column : TerrainColumnSample,
  palette : TerrainBlockPalette,
) -> Unit {
  let (wx, wy, wz) = chunk.block_rxyz_to_block_xyz(rx, ry, rz)
  if !world.contains_y(wy) {
    chunk.update_tile_map(rx, ry, rz, @schema.AIR_ID)
    return
  }
  let biome = column.terrain.surface_biome
  let density = column.density_at(wy)
  let block = if is_terrain_bedrock(world, wx, wy, wz) {
    palette.bedrock
  } else if wy > column.top_solid_wy {
    match column.above_ground {
      Flooded({ level, frozen, }) if wy <= level =>
        if frozen && wy == level {
          palette.ice
        } else {
          palette.water
        }
      Cactus(top) if wy <= top => palette.cactus
      _ => @schema.AIR_ID
    }
  } else if density <= 0.0 {
    fluid_block(column.fluid_at(wy), palette)
  } else if wy > column.top_solid_wy - column.clay_depth {
    palette.clay
  } else if wy == column.top_solid_wy {
    top_surface_block(world, column, palette)
  } else if sandy_surface(biome) &&
    wy >= column.top_solid_wy - column.sand_depth {
    palette.sand
  } else if (biome is @biome.Desert || biome is @biome.DesertLakes) &&
    wy >= column.top_solid_wy - column.sand_depth - DESERT_SANDSTONE_DEPTH {
    palette.sandstone
  } else if wy >= column.top_solid_wy - column.dirt_depth &&
    !(biome is @biome.Mountains) {
    palette.dirt
  } else {
    underground_rock(world, wx, wy, wz, biome, palette)
  }
  chunk.update_tile_map(rx, ry, rz, block)
}

///|
fn chunk_has_terrain_surface(
  chunk : Chunk,
  columns : Array[TerrainColumnSample],
) -> Bool {
  let min_y = chunk.y * CHUNK_Y_SIZE
  let max_y = min_y + CHUNK_Y_SIZE
  columns.any(column => {
    column.top_solid_wy >= min_y && column.top_solid_wy < max_y
  })
}

///|
fn place_biome_trees_in_generated_chunk(
  world : World,
  chunk : Chunk,
  columns : Array[TerrainColumnSample],
  grass : UInt32,
) -> Unit {
  guard chunk.y * CHUNK_Y_SIZE < TREE_LINE &&
    chunk_has_terrain_surface(chunk, columns) else {
    world.apply_pending_to_chunk(chunk)
    return
  }
  let base_x = chunk.x * CHUNK_X_SIZE
  let base_z = chunk.z * CHUNK_Z_SIZE
  place_biome_trees_in_chunk_with_biome(
    world,
    chunk,
    (wx, wz) => {
      let rx = wx - base_x
      let rz = wz - base_z
      columns[rx * CHUNK_Z_SIZE + rz].terrain.surface_biome
    },
    internal_id => internal_id == grass,
  )
}

///|
/// Shared terrain generation (biomes, soil, caves, aquifers) for Infinite and
/// Finite worlds. Finite only differs by its field compression and chunk bounds.
fn fill_terrain(world : World, chunk : Chunk) -> Chunk {
  let palette = TerrainBlockPalette::new()
  let columns : Array[TerrainColumnSample] = []
  let tunnels = TunnelField::new(world)
  for rx in 0..<CHUNK_X_SIZE {
    for rz in 0..<CHUNK_Z_SIZE {
      let (wx, _, wz) = chunk.block_rxyz_to_block_xyz(rx, 0, rz)
      let column = prepare_terrain_column(tunnels, wx, wz)
      columns.push(column)
      for ry in 0..<CHUNK_Y_SIZE {
        fill_terrain_block(world, chunk, rx, ry, rz, column, palette)
      }
    }
  }
  place_biome_trees_in_generated_chunk(world, chunk, columns, palette.grass)
  chunk
}
