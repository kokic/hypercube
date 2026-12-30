///|
pub const SAVE_SCHEMA_VERSION : Int32 = 7

///|
/// Browser-facing summary of a serialized save.
pub struct SaveSummary {
  seed : UInt32
  world_type : String
  game_mode : String
  height : Int32
  saved_at : Double
  block_delta_count : Int32
}

///|
#derive(Debug)
pub struct SaveWorld {
  seed : UInt32
  world_type : @level.WorldType
  height : Int32
  clock : @level.ClockSnapshot
}

///|
#derive(ToJson, FromJson)
priv struct SaveWorldFields {
  seed : UInt32
  world_type : @level.WorldType
  height : Int32
  day_ticks : Double
  elapsed_days : Int32?
}

///|
pub extend SaveWorld with Debug::{to_repr}

///|
pub extend SaveWorld with ToJson::{to_json}

///|
pub extend SaveWorld with FromJson::{from_json}

///|
pub impl ToJson for SaveWorld with fn to_json(self) {
  let { seed, world_type, height, clock } = self
  let { day_ticks, elapsed_days } = clock
  ToJson::to_json(SaveWorldFields::{
    seed,
    world_type,
    height,
    day_ticks,
    elapsed_days: if elapsed_days == 0 { None } else { Some(elapsed_days) },
  })
}

///|
pub impl FromJson for SaveWorld with fn from_json(json, path) {
  let fields : SaveWorldFields = FromJson::from_json(json, path)
  let { seed, world_type, height, day_ticks, elapsed_days } = fields
  guard @level.ClockSnapshot::parse(day_ticks, elapsed_days.unwrap_or(0))
    is Some(clock) else {
    raise path.error("Invalid world clock")
  }
  { seed, world_type, height, clock, }
}

///|
#derive(Debug, ToJson, FromJson)
priv struct SavedCampSpawn {
  x : Int32
  y : Int32
  z : Int32
}

///|
#derive(Debug, ToJson, FromJson)
priv enum SavedRide {
  Skiff
}

///|
#derive(Debug, ToJson, FromJson)
pub struct SavePlayer {
  position : Array[Double]
  yaw : Double
  pitch : Double
  velocity_y : Double
  vitals : @player.Vitals
  priv camp_spawn : SavedCampSpawn?
  priv ride : SavedRide?
}

///|
pub extend SavePlayer with Debug::{to_repr}

///|
pub extend SavePlayer with ToJson::{to_json}

///|
pub extend SavePlayer with FromJson::{from_json}

///|
#derive(Debug, ToJson, FromJson)
pub struct SavePayload {
  version : Int32
  saved_at : Double
  world : SaveWorld
  player : SavePlayer
  inventory : @player.PlayerInventorySnapshot
  block_deltas : Array[@level.BlockDelta]
  entities : Array[@entity.EntitySave]
  dropped_items : Array[@player.DroppedItem]?
  barrels : Array[@player.BarrelInventory]?
  furnaces : Array[@player.FurnaceInventory]?
}

///|
pub extend SavePayload with Debug::{to_repr}

///|
pub extend SavePayload with ToJson::{to_json}

///|
pub extend SavePayload with FromJson::{from_json}

///|
pub fn SavePayload::new(
  saved_at : Double,
  seed : UInt32,
  world_type : @level.WorldType,
  height : Int32,
  clock : @level.ClockSnapshot,
  player : @player.PlayerRuntime,
  block_deltas : Array[@level.BlockDelta],
  entities : Array[@entity.EntitySave],
  dropped_items : Array[@player.DroppedItem],
  containers : Iter[@player.ContainerInventory],
) -> SavePayload {
  let barrels : Array[@player.BarrelInventory] = []
  let furnaces : Array[@player.FurnaceInventory] = []
  for contents in containers {
    match contents {
      Barrel(barrel) => barrels.push(barrel)
      Furnace(furnace) => furnaces.push(furnace)
    }
  }
  let camp_spawn = player.camp_spawn().map(pos => SavedCampSpawn::{
    x: pos.x, y: pos.y, z: pos.z,
  })
  {
    version: SAVE_SCHEMA_VERSION,
    saved_at,
    world: { seed, world_type, height, clock, },
    player: {
      position: player.position(),
      yaw: player.yaw(),
      pitch: player.pitch(),
      velocity_y: player.velocity_y(),
      vitals: player.vitals(),
      camp_spawn,
      ride: if player.is_boating() { Some(Skiff) } else { None },
    },
    inventory: player.inventory_snapshot(),
    block_deltas,
    entities,
    dropped_items: if dropped_items.is_empty() {
      None
    } else {
      Some(dropped_items.copy())
    },
    barrels: if barrels.is_empty() { None } else { Some(barrels) },
    furnaces: if furnaces.is_empty() { None } else { Some(furnaces) },
  }
}

///|
pub fn SavePayload::matches_world(
  self : SavePayload,
  seed : UInt32,
  world_type : String,
  height : Int32,
) -> Bool {
  self.world.seed == seed &&
  @level.world_type_name(self.world.world_type) == world_type &&
  self.world.height == height
}

///|
pub fn SavePayload::player(self : SavePayload) -> SavePlayer {
  self.player
}

///|
pub fn SavePlayer::position(self : SavePlayer) -> Array[Double] {
  self.position.copy()
}

///|
pub fn SavePlayer::yaw(self : SavePlayer) -> Double {
  self.yaw
}

///|
pub fn SavePlayer::pitch(self : SavePlayer) -> Double {
  self.pitch
}

///|
pub fn SavePlayer::velocity_y(self : SavePlayer) -> Double {
  self.velocity_y
}

///|
pub fn SavePlayer::vitals(self : SavePlayer) -> @player.Vitals {
  self.vitals
}

///|
pub fn SavePlayer::is_boating(self : SavePlayer) -> Bool {
  self.ride is Some(Skiff)
}

///|
pub fn SavePlayer::camp_spawn(self : SavePlayer) -> @schema.BlockPos? {
  self.camp_spawn.map(pos => @schema.BlockPos(pos.x, pos.y, pos.z))
}

///|
pub fn SavePayload::inventory(
  self : SavePayload,
) -> @player.PlayerInventorySnapshot {
  self.inventory
}

///|
pub fn SavePayload::block_deltas(
  self : SavePayload,
) -> Array[@level.BlockDelta] {
  self.block_deltas
}

///|
pub fn SavePayload::entities(self : SavePayload) -> Array[@entity.EntitySave] {
  self.entities
}

///|
pub fn SavePayload::dropped_items(
  self : SavePayload,
) -> Array[@player.DroppedItem] {
  self.dropped_items.map_or([], items => items.copy())
}

///|
pub fn SavePayload::container_inventories(
  self : SavePayload,
) -> Iter[@player.ContainerInventory] {
  let barrels = self.barrels.unwrap_or([]).iter().map(b => @player.ContainerInventory::Barrel(b))
  let furnaces = self.furnaces.unwrap_or([]).iter().map(f => @player.ContainerInventory::Furnace(f))
  barrels.concat(furnaces)
}

///|
pub fn SavePayload::encode(self : SavePayload) -> String {
  self.to_json().stringify()
}
