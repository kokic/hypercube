///|
#derive(Debug)
pub(all) enum WorldType {
  Flat
  Infinite
  PreClassic
  Finite
  Design
}

///|
pub extend WorldType with Debug::{to_repr}

///|
let world_types : FixedArray[WorldType] = [
  Flat, Infinite, PreClassic, Finite, Design,
]

///|
pub fn world_type_name(kind : WorldType) -> String {
  match kind {
    WorldType::Flat => "Flat"
    WorldType::Infinite => "Infinite"
    WorldType::PreClassic => "PreClassic"
    WorldType::Finite => "Finite"
    WorldType::Design => "Design"
  }
}

///|
pub fn world_type_from_name(name : String) -> WorldType? {
  for kind in world_types {
    if world_type_name(kind) == name {
      return Some(kind)
    }
  }
  None
}

///|
pub impl ToJson for WorldType with fn to_json(self) {
  Json::string(world_type_name(self))
}

///|
pub impl FromJson for WorldType with fn from_json(json, path) {
  guard json is String(name) && world_type_from_name(name) is Some(kind) else {
    raise path.error("Unknown world type")
  }
  kind
}

///|
#export_name("getWorldTypeNames")
pub fn get_world_type_names() -> FixedArray[String] {
  world_types.map(world_type_name)
}

///|
#export_name("defaultWorldTypeName")
pub fn default_world_type_name() -> String {
  world_type_name(world_types[0])
}

///|
#export_name("isWorldTypeName")
pub fn is_world_type_name(name : String) -> Bool {
  world_type_from_name(name) is Some(_)
}
