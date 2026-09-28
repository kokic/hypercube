///|
/// Opaque RGB color in the range 0..1. Voxel worlds contain full solid cubes.
pub(all) struct Color {
  r : Float
  g : Float
  b : Float
} derive(Eq, Debug)

///|
pub extend Color with Eq::{equal, not_equal}

///|
pub extend Color with Debug::{to_repr}
