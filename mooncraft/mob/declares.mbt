///|
pub struct MobSpawnRequest {
  id : String
  kind : @entity.MobKind
  x : Double
  y : Double
  z : Double
  animation : String
  upside_down : Bool
  yaw : Double
  scale : Array[Double]
}

///|
pub fn MobSpawnRequest::new(
  id : String,
  kind : @entity.MobKind,
  x : Double,
  y : Double,
  z : Double,
  animation~ : String = mob_spec(kind).idle_animation,
  upside_down~ : Bool = false,
  yaw~ : Double = 0.0,
  scale : Array[Double],
) -> MobSpawnRequest {
  { id, kind, x, y, z, animation, upside_down, yaw, scale, }
}

///|
pub struct MobSpec {
  model_url : String
  motion_url : String?
  arrival_animation : String?
  texture_url : String
  render_y_offset : Double
  scale : Array[Double]
  move_speed : Double
  turn_speed : Double
  idle_animation : String
  walk_animation : String
}

///|
priv enum RenderChange {
  Spawn(@gltf.GltfEntityConfig)
  Despawn(String)
}

///|
/// Owns the entities, navigation and render queue of a single world.
struct MobRuntime {
  entity_runtime : @entity.EntityRuntime
  commandable : Map[String, MobOrders]
  navigation_requests : @hashmap.HashMap[String, NavigationRequest]
  path_searches : @hashmap.HashMap[String, PathSearch]
  pending_render : Array[RenderChange]
  mut wildlife : WoodhenHabitat
  mut rockshells : RockshellHabitat
  animation_requests : Map[String, @gltf.AnimationRequest]
  mut zombie_attack_remaining : Double
}

///|
pub fn MobRuntime::new() -> MobRuntime {
  {
    entity_runtime: @entity.EntityRuntime::new(),
    commandable: {},
    navigation_requests: @hashmap.HashMap([]),
    path_searches: @hashmap.HashMap([]),
    pending_render: [],
    wildlife: WoodhenHabitat::new(),
    rockshells: RockshellHabitat::new(),
    animation_requests: {},
    zombie_attack_remaining: 0.0,
  }
}

///|
pub fn mob_spec(kind : @entity.MobKind) -> MobSpec {
  match kind {
    Zombie => zombie_spec()
    Rabbit => rabbit_spec()
    Moonbit => moonbit_spec()
    Snowman => snowman_spec()
    Woodhen => woodhen_spec()
    Rockshell => rockshell_spec()
  }
}
