///|
fn Shape::is_torch(self : Shape) -> Bool {
  match self {
    Torch | RedstoneTorch | RedstoneTorchClassic => true
    _ => false
  }
}

///|
pub fn is_grass(name : @schema.UniqueID) -> Bool {
  name is ("grass" | "pre-classic.grass")
}

///|
/// The face points from the support voxel into the placement voxel.
pub fn Block::can_place_on(
  self : Block,
  support_id : UInt32,
  face : @shape.FaceName,
) -> Bool {
  if self.shape is Plant(_) {
    return face is PosY &&
      lookup_by_internal_id(support_id) is Some(soil) &&
      (is_grass(soil.name) || soil.name == "dirt")
  }
  guard self.shape.is_torch() else { true }
  guard !(face is NegY) else { false }
  guard lookup_by_internal_id(support_id) is Some(support) else { false }
  guard !support.shape.is_torch() else { false }
  let (x, y, z) = face.normal()
  let normal = [x, y, z]
  let state = @genus.Torch::state_from_face(face)
  // One collision box must reach the shared plane and cover the torch footprint.
  let torch = @genus.Torch::shape_box_by_state(state)
  support
  .collision_boxes()
  .any(box => {
    for axis, direction in normal {
      let covers = match direction {
        1 => box.max[axis] == 1.0F
        -1 => box.min[axis] == 0.0F
        _ =>
          box.min[axis] <= torch.min[axis] && box.max[axis] >= torch.max[axis]
      }
      guard covers else { break false }
    } nobreak {
      true
    }
  })
}
