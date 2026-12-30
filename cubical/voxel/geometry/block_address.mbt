///|
/// A world voxel resolved into chunk coordinates and local coordinates.
/// The chunk size must be positive; local coordinates are always in 0..<size.
pub struct BlockAddress {
  cx : Int32
  cy : Int32
  cz : Int32
  x : Int32
  y : Int32
  z : Int32
}

///|
pub fn BlockAddress::new(
  size : Int32,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> BlockAddress {
  let cx = @util.floor_div(wx, size)
  let cy = @util.floor_div(wy, size)
  let cz = @util.floor_div(wz, size)
  { cx, cy, cz, x: wx - cx * size, y: wy - cy * size, z: wz - cz * size, }
}

///|
pub fn BlockAddress::chunk_key(self : BlockAddress) -> String {
  "\{self.cx},\{self.cy},\{self.cz}"
}

///|
pub fn BlockAddress::column_key(self : BlockAddress) -> String {
  "\{self.cx},\{self.cz}"
}

///|
/// YZX storage index, optionally including a surrounding neighbor layer.
pub fn BlockAddress::index(
  self : BlockAddress,
  stride : Int32,
  padding~ : Int32 = 0,
) -> Int32 {
  ((self.y + padding) * stride + self.z + padding) * stride + self.x + padding
}
