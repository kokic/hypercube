///|
pub using @geometry {type FaceName, type FaceGeom, faces}

///|
/// Per-face texture layer indices.
pub(all) struct FaceLayerIndices {
  pos_x : Int
  neg_x : Int
  pos_y : Int
  neg_y : Int
  pos_z : Int
  neg_z : Int
}
