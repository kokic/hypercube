///|
pub fn compute_placement_state(
  internal_id : UInt32,
  block : Array[Int32],
  prev : Array[Int32],
  player_pos~ : Array[Double] = [],
  click~ : (Float, Float, Float) = (0.0F, 0.0F, 0.0F),
) -> UInt32 {
  lookup_by_internal_id(internal_id)
  .map(def => {
    (def.profile().placement_state)(def.state, block, prev, player_pos, click)
  })
  .unwrap_or(0)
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
pub fn merge_slab_on_face(
  held_id : UInt32,
  existing_id : UInt32,
  face : @shape.FaceName,
) -> (UInt32, UInt32)? {
  guard lookup_by_internal_id(held_id) is Some(held) else { None }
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
