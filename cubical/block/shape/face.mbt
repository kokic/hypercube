///|
pub using @geometry {type FaceName, type FaceGeom, faces}

///|
/// Per-face texture layer indices.
pub(all) struct FaceLayerIndices {
  pos_x : Int32
  neg_x : Int32
  pos_y : Int32
  neg_y : Int32
  pos_z : Int32
  neg_z : Int32
}
