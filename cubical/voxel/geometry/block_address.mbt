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

///|
/// Chunks whose exposed faces can change after editing this voxel: its owner
/// followed by face-adjacent chunks at boundaries. Residency is caller policy.
pub fn BlockAddress::affected_chunks(
  self : BlockAddress,
  size : Int32,
) -> Array[(Int32, Int32, Int32)] {
  let chunks = [(self.cx, self.cy, self.cz)]
  for face in [FaceName::NegX, PosX, NegY, PosY, NegZ, PosZ] {
    guard face.touches_chunk_boundary(self.x, self.y, self.z, size) else {
      continue
    }
    let (dx, dy, dz) = face.normal()
    chunks.push((self.cx + dx, self.cy + dy, self.cz + dz))
  }
  chunks
}
