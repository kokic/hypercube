///|
pub(all) enum Weather {
  Clear
  Rain
  Snow
}

///|
pub struct World {
  seed : UInt32
  kind : WorldType
  height : Int32
  noise : @util.PerlinNoise
  terrain_noise : TerrainNoiseRouter
  priv pending_tree_blocks : @hashmap.HashMap[String, Array[BlockPlacement]]
  priv mut day_ticks : Double
  priv mut weather : Weather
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
    day_ticks: DAY_TICKS.to_double() / 4.0,
    weather: Clear,
  }
}

///|
pub fn World::weather(self : World) -> Weather {
  self.weather
}

///|
pub fn World::set_weather(self : World, weather : Weather) -> Unit {
  self.weather = weather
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
