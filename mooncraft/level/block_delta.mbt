///|
/// A persistent voxel override applied after procedural world generation.
#derive(Debug, ToJson, FromJson)
pub struct BlockDelta {
  x : Int32
  y : Int32
  z : Int32
  id : String
}

///|
pub extend BlockDelta with Debug::{to_repr}

///|
pub extend BlockDelta with ToJson::{to_json}

///|
pub extend BlockDelta with FromJson::{from_json}

///|
pub fn BlockDelta::new(
  x : Int32,
  y : Int32,
  z : Int32,
  id : String,
) -> BlockDelta {
  { x, y, z, id, }
}
