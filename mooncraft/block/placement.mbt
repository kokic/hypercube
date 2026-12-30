///|
/// Pick the material that places this family, not the result of harvesting it.
pub fn placement_material(id : @schema.InternalID) -> @item.UseTarget? {
  let base_id = @schema.encode_variant(@schema.decode_block_id(id), 0)
  guard lookup_by_internal_id(base_id) is Some(base) && base.is_selectable() else {
    None
  }
  if base.shape is Plant(WheatShoot) {
    return @item.lookup_by_name(@item.WHEAT_SEEDS).map(item => KnownItem(item))
  }
  guard base.category == @item.Block else { None }
  Some(KnownBlock(base.name))
}

///|
/// Attachments are checked against the final wall, floor or ceiling
/// by the same edit planner that handles blueprints and support changes.
pub fn Block::placed_id(
  self : Block,
  support : @schema.InternalID,
  face : @shape.FaceName,
  pos : @schema.BlockPos,
  player_pos : Array[Double],
  click : (Float, Float, Float),
) -> @schema.InternalID? {
  let state = match self.shape {
    Slab if self.state != @genus.SLAB_DOUBLE_STATE =>
      if @genus.place_top_half(face, click.1) { 1U } else { 0U }
    Stairs(_) => {
      let stair = @genus.Stair::{
        direction: @genus.HorizontalFacing::from_player(player_pos, pos.x, pos.z),
        is_inverted: @genus.place_top_half(face, click.1),
      }
      stair.state()
    }
    VerticalSlab if self.state != @genus.VERTICAL_SLAB_DOUBLE_STATE =>
      @genus.VerticalSlab::state_from_placement(face, click)
    Lantern => {
      guard face is (PosY | NegY) else { return None }
      if face is NegY { 1U } else { 0U }
    }
    Ladder(_) | Trapdoor(_) => {
      guard @genus.HorizontalFacing::from_face(face) is Some(direction) else {
        return None
      }
      direction.state()
    }
    Plant(_) => {
      guard face is PosY && is_plant_soil(support) else { return None }
      self.state
    }
    shape if shape.is_torch() => {
      guard @genus.TorchMount::from_face(face) is Some(mount) else { return None }
      mount.state
    }
    _ => self.facing_state(face, pos, player_pos)
  }
  Some(self.internal_id(state~))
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
