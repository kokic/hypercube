///|
const DETAIL_SCALE : Double = 26.0

///|
const DESERT_SAND_DEPTH_MIN : Int32 = 4

///|
const DESERT_SAND_DEPTH_MAX : Int32 = 7

///|
const DESERT_SAND_SCALE : Double = 24.0

///|
pub const DESERT_SANDSTONE_DEPTH : Int32 = 4

///|
fn smoothstep(edge0 : Double, edge1 : Double, value : Double) -> Double {
  let t = @util.clamp01((value - edge0) / (edge1 - edge0))
  t * t * (3.0 - 2.0 * t)
}

///|
/// River corridors follow the valleys of the same weirdness field as mountains.
/// Smooth banks merge into the continental shelf without a biome height switch.
fn river_valley_weight(sample : @biome.BiomeSample) -> Double {
  river_channel_weight(sample) * smoothstep(-0.22, -0.11, sample.continental)
}

///|
fn river_channel_weight(sample : @biome.BiomeSample) -> Double {
  1.0 - smoothstep(0.04, 0.12, sample.river)
}

///|
fn preliminary_surface_height(shape : TerrainShape, world : World) -> Int32 {
  world
  .terrain_wy_at_field_y(128.0 + shape.offset * 128.0)
  .round()
  .to_int()
  .max(world.min_y() + 5)
  .min(world.max_y() - 16)
}

///|
/// Classify the climate and preliminary terrain, not the final waterline.
/// Height thresholds are derived from the canonical field lines so Finite keeps
/// the same biome layout as Infinite.
fn terrain_surface_biome(
  world : World,
  sample : @biome.BiomeSample,
  height : Int32,
) -> @biome.Biome {
  let mountain_line = world.terrain_wy_at_field_y(140.0).round().to_int()
  let windswept_line = world.terrain_wy_at_field_y(95.0).round().to_int()
  let beach_line = world
    .terrain_wy_at_field_y((SEA_LEVEL + 3).to_double())
    .round()
    .to_int()
  let sea = world.sea_level()
  match () {
    _ if sample.continental < -0.455 => @biome.DeepOcean
    _ if sample.continental < -0.19 => @biome.Ocean
    _ if sample.river < 0.045 && height < sea =>
      if freezes_surface_water(sample) {
        @biome.FrozenRiver
      } else {
        @biome.River
      }
    _ if sample.continental < -0.11 && height <= beach_line => @biome.Beach
    _ if height >= mountain_line => @biome.Mountains
    _ if height >= windswept_line && sample.erosion < -0.35 =>
      @biome.WindsweptHills
    _ if sample.temperature > 0.2 && sample.humidity < 0.1 => @biome.Desert
    _ if sample.humidity > 0.0 => @biome.Forest
    _ => @biome.Plains
  }
}

///|
fn freezes_surface_water(sample : @biome.BiomeSample) -> Bool {
  sample.temperature < -0.45
}

///|
priv struct SurfaceWater {
  level : Int32
  frozen : Bool
}

///|
/// Only the open column above the carved ground fills to sea level. Enclosed
/// aquifers below it do not affect the bed material or freeze at the surface.
fn surface_water(
  world : World,
  column : TerrainColumn,
  ground_y : Int32,
) -> SurfaceWater? {
  let level = world.sea_level()
  guard ground_y < level else { None }
  Some({ level, frozen: freezes_surface_water(column.sample), })
}

///|
/// Highest generated solid terrain block, including ice but not decoration.
pub fn surface_height(world : World, wx : Int32, wz : Int32) -> Int32 {
  match world.kind {
    WorldType::Flat => flat_surface_height()
    WorldType::PreClassic => preclassic_surface_height(world, wx, wz)
    WorldType::Design => design_surface_height()
    WorldType::Infinite | WorldType::Finite => {
      let terrain = terrain_column(world, wx, wz)
      let top = carved_surface_y(world, terrain)
      match surface_water(world, terrain, top) {
        Some({ level, frozen: true, }) => level
        _ => top
      }
    }
  }
}

///|
fn surface_dirt_depth(world : World, wx : Int32, wz : Int32) -> Int32 {
  let x = world.terrain_field_x(wx)
  let z = world.terrain_field_z(wz)
  let detail = world.terrain_noise.detail
    .gen2d(x / DETAIL_SCALE, z / DETAIL_SCALE)
    .abs()
  3 + (detail * 2.5).floor().to_int()
}

///|
/// Shallow water spans four terrain-field units; deposits are whole blocks.
fn shore_clay_depth(
  world : World,
  column : TerrainColumn,
  top : Int32,
  water : SurfaceWater?,
) -> Int32 {
  guard water is Some({ level, .. }) else { 0 }
  let field_depth = (level - top).to_double() * world.terrain_field_scale()
  guard field_depth <= 4.0 else { 0 }
  let deposit = world.terrain_noise.detail.gen2d(
    world.terrain_field_x(column.wx) / 15.0,
    world.terrain_field_z(column.wz) / 15.0,
  )
  if deposit > 0.3 {
    2
  } else if deposit > 0.11 {
    1
  } else {
    0
  }
}

///|
fn desert_sand_depth(world : World, wx : Int32, wz : Int32) -> Int32 {
  let x = world.terrain_field_x(wx)
  let z = world.terrain_field_z(wz)
  let t = world.terrain_noise.detail
    .gen2d(x / DESERT_SAND_SCALE, z / DESERT_SAND_SCALE)
    .abs()
  DESERT_SAND_DEPTH_MIN +
  (t * (DESERT_SAND_DEPTH_MAX - DESERT_SAND_DEPTH_MIN).to_double())
  .floor()
  .to_int()
}
