///|
pub enum Facing {
  None
  Axis
  Horizontal
  Six
}

///|
pub fn toggled_fence_gate(id : @schema.InternalID) -> @schema.InternalID? {
  guard lookup_by_internal_id(id) is Some(block) &&
    block.shape is FenceGate(gate) else {
    None
  }
  let toggled = { ..gate, is_open: !gate.is_open, }
  Some(block.internal_id(state=toggled.state()))
}

///|
/// Empty-hand use changes only the orientation of a full cube, never its
/// occupied volume. Horizontal fronts face the player as on initial placement.
pub fn Block::reoriented(
  self : Block,
  face : @shape.FaceName,
  wx : Int32,
  wz : Int32,
  player_pos : Array[Double],
) -> @schema.InternalID? {
  guard self.shape is Cube else { None }
  let state = match self.facing {
    Axis => face.axis_index().reinterpret_as_uint()
    Six => @genus.SixFacing::state_from_face(face)
    Horizontal if player_pos.length() >= 3 =>
      @genus.HorizontalFacing::state_from_player(player_pos, wx, wz)
    _ => return None
  }
  guard state != self.state else { None }
  Some(self.internal_id(state~))
}
