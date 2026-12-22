///|
#derive(Debug, ToJson, FromJson)
pub struct EntityPosition {
  x : Double
  y : Double
  z : Double
}

///|
pub extend EntityPosition with Debug::{to_repr}

///|
pub extend EntityPosition with ToJson::{to_json}

///|
pub extend EntityPosition with FromJson::{from_json}

///|
pub fn EntityPosition::new(
  x : Double,
  y : Double,
  z : Double,
) -> EntityPosition {
  { x, y, z, }
}

///|
#derive(Debug, ToJson, FromJson)
pub(all) enum MobKind {
  Zombie
  Rabbit
  Snowman
  Moonbit
}

///|
pub extend MobKind with Debug::{to_repr}

///|
pub extend MobKind with ToJson::{to_json}

///|
pub extend MobKind with FromJson::{from_json}

///|
pub fn MobKind::from_name(name : StringView) -> MobKind? {
  match name {
    "zombie" => Some(Zombie)
    "rabbit" => Some(Rabbit)
    "moonbit" => Some(Moonbit)
    "snowman" => Some(Snowman)
    _ => None
  }
}

///|
#derive(Debug, ToJson, FromJson)
#warnings("-unused_constructor")
pub(all) enum ProjectileKind {
  Arrow
  Fireball
}

///|
pub extend ProjectileKind with Debug::{to_repr}

///|
pub extend ProjectileKind with ToJson::{to_json}

///|
pub extend ProjectileKind with FromJson::{from_json}

///|
#derive(Debug, ToJson, FromJson)
#warnings("-unused_constructor")
pub(all) enum EntityKind {
  Mob(MobKind)
  Projectile(ProjectileKind)
  ItemDrop
}

///|
pub extend EntityKind with Debug::{to_repr}

///|
pub extend EntityKind with ToJson::{to_json}

///|
pub extend EntityKind with FromJson::{from_json}

///|
#derive(Debug)
pub struct EntitySpawn {
  id : String
  kind : EntityKind
  position : EntityPosition
  render_y_offset : Double
  move_speed : Double
  turn_speed : Double
  upside_down : Bool
  yaw : Double
}

///|
pub extend EntitySpawn with Debug::{to_repr}

///|
pub fn EntitySpawn::new(
  id : String,
  kind : EntityKind,
  x : Double,
  y : Double,
  z : Double,
  render_y_offset : Double,
  move_speed : Double,
  turn_speed : Double,
  upside_down~ : Bool = false,
  yaw~ : Double = 0.0,
) -> EntitySpawn {
  {
    id,
    kind,
    position: EntityPosition::new(x, y, z),
    render_y_offset,
    move_speed,
    turn_speed,
    upside_down,
    yaw,
  }
}

///|
#derive(Debug)
pub struct EntitySnapshot {
  id : String
  kind : EntityKind
  position : EntityPosition
  yaw : Double
  render_y_offset : Double
  upside_down : Bool
}

///|
pub extend EntitySnapshot with Debug::{to_repr}

///|
/// Persistent movement state for an entity that was moving when the world was saved.
#derive(Debug, ToJson, FromJson)
pub struct EntityMovementSave {
  waypoints : Array[EntityPosition]
  next_index : Int32
  started : Bool
}

///|
pub extend EntityMovementSave with Debug::{to_repr}

///|
pub extend EntityMovementSave with ToJson::{to_json}

///|
pub extend EntityMovementSave with FromJson::{from_json}

///|
/// Complete persistent state owned by the entity runtime.
#derive(Debug, ToJson, FromJson)
pub struct EntitySave {
  id : String
  kind : EntityKind
  position : EntityPosition
  yaw : Double
  render_y_offset : Double
  move_speed : Double
  turn_speed : Double
  upside_down : Bool
  movement : EntityMovementSave?
}

///|
pub extend EntitySave with Debug::{to_repr}

///|
pub extend EntitySave with ToJson::{to_json}

///|
pub extend EntitySave with FromJson::{from_json}

///|
#derive(Debug)
pub enum EntityEvent {
  MovementStarted(String)
  WaypointReached(String, Int32)
  MovementCompleted(String)
  MovementCancelled(String)
}

///|
pub extend EntityEvent with Debug::{to_repr}
