///|
pub struct World {
  seed : UInt32
  kind : WorldType
  height : Int32
  noise : @util.PerlinNoise
  terrain_noise : TerrainNoiseRouter
  priv pending_tree_blocks : @hashmap.HashMap[String, Array[BlockPlacement]]
  priv mut feature_trace : FeatureTrace?
  priv mut clock_ticks : Double
  priv mut weather_mode : WeatherMode
}

///|
pub fn World::new(
  seed~ : UInt32 = @env.now().to_uint(),
  world_type~ : WorldType = WorldType::PreClassic,
  height~ : Int32 = INFINITE_WORLD_DEFAULT_HEIGHT,
) -> World {
  let noise = @util.PerlinNoise::new(seed~)
  let terrain_noise = TerrainNoiseRouter::new(seed)
  World::{
    seed,
    kind: world_type,
    height: world_type.resolve_height(height),
    noise,
    terrain_noise,
    pending_tree_blocks: @hashmap.HashMap([]),
    feature_trace: None,
    clock_ticks: DAY_TICKS.to_double() / 4.0,
    weather_mode: Natural(None),
  }
}

///|
priv struct FeatureTrace {
  targets : Array[@schema.BlockPos]
  sites : Map[(Int32, Int32, Int32), Bool]
}

///|
pub fn World::trace_surface_features(
  self : World,
  targets : Array[@schema.BlockPos],
) -> Unit {
  self.feature_trace = Some({ targets, sites: Map([]), })
}

///|
/// Sample this generation's substrate before trees and structures, including
/// before any cuts for foundations. Cacti already occupy exposed air at this
/// stage. A site is evidence only for an unedited, occupied cell after placement.
fn FeatureTrace::capture(
  self : FeatureTrace,
  chunks : Array[Chunk],
  cactus? : UInt32,
) -> Unit {
  let origin = chunks[0]
  for { x, y, z } in self.targets {
    let address = BlockAddress::new(CHUNK_X_SIZE, x, y, z)
    let layer = address.cy - origin.y
    guard address.cx == origin.x && address.cz == origin.z &&
      layer >= 0 && layer < chunks.length() else { continue }
    let id = chunks[layer].tile_map[address.index(CHUNK_X_SIZE)]
    self.sites[(x, y, z)] = id == @schema.AIR_ID || cactus == Some(id)
  }
}

///|
pub fn World::take_feature_sites(
  self : World,
) -> (Int32, Int32, Int32) -> Bool {
  let captured = self.feature_trace
  self.feature_trace = None
  (x, y, z) => captured is Some(trace) && trace.sites.get((x, y, z)) == Some(true)
}

///|
pub fn World::seed(self : World) -> UInt32 {
  self.seed
}

///|
pub fn World::world_type(self : World) -> WorldType {
  self.kind
}

///|
/// New worlds may normalize a requested height; persisted worlds must already
/// have this exact span before block coordinates can be restored.
pub fn WorldType::resolve_height(self : WorldType, height : Int32) -> Int32 {
  match self {
    Infinite => normalize_infinite_world_height(height)
    Flat => WORLD_MAX_Y - WORLD_MIN_Y + 1
    Finite => FINITE_WORLD_Y_SIZE
    PreClassic => PRECLASSIC_WORLD_Y_SIZE
    Design => DESIGN_WORLD_Y_SIZE
  }
}

///|
pub fn World::height(self : World) -> Int32 {
  self.height
}

///|
fn WorldType::min_y(self : WorldType) -> Int32 {
  match self {
    WorldType::Finite => FINITE_MIN_Y
    WorldType::PreClassic => PRECLASSIC_MIN_Y
    WorldType::Design => DESIGN_MIN_Y
    _ => WORLD_MIN_Y
  }
}

///|
fn WorldType::max_y(self : WorldType, height : Int32) -> Int32 {
  self.min_y() + height - 1
}

///|
/// A resident chunk can extend beyond the last playable row.
fn WorldType::contains_y(self : WorldType, height : Int32, y : Int32) -> Bool {
  y >= self.min_y() && y <= self.max_y(height)
}

///|
/// Editing depends only on the world kind and its resolved height, not terrain.
pub fn WorldType::can_edit_block(
  self : WorldType,
  x : Int32,
  y : Int32,
  z : Int32,
  height~ : Int32,
) -> Bool {
  match self {
    Design => design_canvas_contains(x, y, z)
    _ => self.contains_y(height, y)
  }
}

///|
pub fn World::min_y(self : World) -> Int32 {
  self.kind.min_y()
}

///|
pub fn World::max_y(self : World) -> Int32 {
  self.kind.max_y(self.height)
}

///|
pub fn World::contains_y(self : World, y : Int32) -> Bool {
  self.kind.contains_y(self.height, y)
}

///|
pub fn World::can_edit_block(
  self : World,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  self.kind.can_edit_block(x, y, z, height=self.height)
}
