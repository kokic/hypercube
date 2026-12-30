///|
/// Face identifier aligned with axis-aligned cube normals.
pub(all) enum FaceName {
  /// X+ face (normal = (1, 0, 0))
  PosX
  /// X- face (normal = (-1, 0, 0))
  NegX
  /// Y+ face (normal = (0, 1, 0))
  PosY
  /// Y- face (normal = (0, -1, 0))
  NegY
  /// Z+ face (normal = (0, 0, 1))
  PosZ
  /// Z- face (normal = (0, 0, -1))
  NegZ
}

///|
pub fn FaceName::index(face : FaceName) -> Int32 {
  match face {
    FaceName::PosX => 0
    FaceName::NegX => 1
    FaceName::PosY => 2
    FaceName::NegY => 3
    FaceName::PosZ => 4
    FaceName::NegZ => 5
  }
}

///|
pub fn FaceName::normal(face : FaceName) -> (Int32, Int32, Int32) {
  match face {
    FaceName::PosX => (1, 0, 0)
    FaceName::NegX => (-1, 0, 0)
    FaceName::PosY => (0, 1, 0)
    FaceName::NegY => (0, -1, 0)
    FaceName::PosZ => (0, 0, 1)
    FaceName::NegZ => (0, 0, -1)
  }
}

///|
/// Whether this face of a local voxel lies on the boundary of its chunk.
pub fn FaceName::touches_chunk_boundary(
  self : FaceName,
  x : Int32,
  y : Int32,
  z : Int32,
  size : Int32,
) -> Bool {
  match self {
    PosX => x == size - 1
    NegX => x == 0
    PosY => y == size - 1
    NegY => y == 0
    PosZ => z == size - 1
    NegZ => z == 0
  }
}

///|
pub fn FaceName::axis_index(face : FaceName) -> Int32 {
  match face {
    FaceName::PosX | FaceName::NegX => 1
    FaceName::PosY | FaceName::NegY => 0
    FaceName::PosZ | FaceName::NegZ => 2
  }
}

///|
pub fn FaceName::neighbor(
  self : FaceName,
  pos : @schema.BlockPos,
) -> @schema.BlockPos {
  let (dx, dy, dz) = self.normal()
  @schema.BlockPos(pos.x + dx, pos.y + dy, pos.z + dz)
}

///|
/// Geometric definition for a cube face (normal + corners).
pub struct FaceGeom {
  name : FaceName
  normal : (Int32, Int32, Int32)
  corners : Array[(Int32, Int32, Int32)]
}

///|
pub let faces : Array[FaceGeom] = [
  FaceGeom::{
    name: FaceName::PosX,
    normal: FaceName::normal(FaceName::PosX),
    corners: [(1, 0, 0), (1, 0, 1), (1, 1, 1), (1, 1, 0)],
  },
  FaceGeom::{
    name: FaceName::NegX,
    normal: FaceName::normal(FaceName::NegX),
    corners: [(0, 0, 1), (0, 0, 0), (0, 1, 0), (0, 1, 1)],
  },
  FaceGeom::{
    name: FaceName::PosY,
    normal: FaceName::normal(FaceName::PosY),
    corners: [(0, 1, 1), (0, 1, 0), (1, 1, 0), (1, 1, 1)],
  },
  FaceGeom::{
    name: FaceName::NegY,
    normal: FaceName::normal(FaceName::NegY),
    corners: [(0, 0, 0), (0, 0, 1), (1, 0, 1), (1, 0, 0)],
  },
  FaceGeom::{
    name: FaceName::PosZ,
    normal: FaceName::normal(FaceName::PosZ),
    corners: [(1, 0, 1), (0, 0, 1), (0, 1, 1), (1, 1, 1)],
  },
  FaceGeom::{
    name: FaceName::NegZ,
    normal: FaceName::normal(FaceName::NegZ),
    corners: [(0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 1, 0)],
  },
]
