///|
pub fn Block::placed_id(
  self : Block,
  face : @shape.FaceName,
  pos : @schema.BlockPos,
  player_pos : Array[Double],
  click : (Float, Float, Float),
) -> @schema.InternalID {
  let state = match self.shape {
    Slab if self.state != @genus.SLAB_DOUBLE_STATE =>
      @genus.Slab::state_from_placement(face, click)
    VerticalSlab if self.state != @genus.VERTICAL_SLAB_DOUBLE_STATE =>
      @genus.VerticalSlab::state_from_placement(face, click)
    Lantern => if face is NegY { 1U } else { 0U }
    shape if shape.is_torch() => @genus.Torch::state_from_face(face)
    _ => self.facing_state(face, pos, player_pos)
  }
  self.internal_id(state~)
}

///|
fn Block::slab_double_state(self : Block) -> UInt32? {
  match self.shape {
    Shape::Slab if self.state < @genus.SLAB_DOUBLE_STATE =>
      Some(@genus.SLAB_DOUBLE_STATE)
    Shape::VerticalSlab if self.state < @genus.VERTICAL_SLAB_DOUBLE_STATE =>
      Some(@genus.VERTICAL_SLAB_DOUBLE_STATE)
    _ => None
  }
}

///|
fn Block::opposite_half(self : Block) -> UInt32 {
  self.internal_id(state=self.state ^ 1U)
}

///|
/// Merge only complementary halves of the same slab family and material.
pub fn merge_slab_halves(first_id : UInt32, second_id : UInt32) -> UInt32? {
  guard lookup_by_internal_id(first_id) is Some(first) else { None }
  guard first.slab_double_state() is Some(double_state) else { None }
  guard second_id == first.opposite_half() else { None }
  Some(first.internal_id(state=double_state))
}

///|
/// Return both the merged voxel and the half added through the clicked face.
pub fn Block::merge_slab_on_face(
  held : Block,
  existing_id : UInt32,
  face : @shape.FaceName,
) -> (UInt32, UInt32)? {
  guard lookup_by_internal_id(existing_id) is Some(existing) else { None }
  guard held.id == existing.id && held.slab_double_state() is Some(_) else {
    None
  }
  guard existing.slab_double_state() is Some(double_state) else { None }
  let fills_empty_half = match (existing.shape, existing.state, face) {
    (Shape::Slab, 0, @shape.FaceName::PosY)
    | (Shape::Slab, 1, @shape.FaceName::NegY)
    | (Shape::VerticalSlab, 0, @shape.FaceName::PosX)
    | (Shape::VerticalSlab, 1, @shape.FaceName::NegX)
    | (Shape::VerticalSlab, 2, @shape.FaceName::PosZ)
    | (Shape::VerticalSlab, 3, @shape.FaceName::NegZ) => true
    _ => false
  }
  guard fills_empty_half else { None }
  Some((existing.internal_id(state=double_state), existing.opposite_half()))
}
