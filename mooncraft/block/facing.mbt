///|
pub enum Facing {
  None
  Axis
  Horizontal
  Six
}

///|
pub struct PanelToggle {
  current : Block
  next : @schema.InternalID
}

///|
pub fn panel_toggle(id : @schema.InternalID) -> PanelToggle? {
  guard lookup_by_internal_id(id) is Some(block) &&
    block.shape is (FenceGate(panel) | Trapdoor(panel)) else {
    None
  }
  let toggled = { ..panel, is_open: !panel.is_open, }
  Some({ current: block, next: block.internal_id(state=toggled.state()) })
}

///|
fn Block::facing_state(
  self : Block,
  face : @shape.FaceName,
  pos : @schema.BlockPos,
  player_pos : Array[Double],
) -> UInt32 {
  match self.facing {
    Axis => face.axis_index().reinterpret_as_uint()
    Six => @genus.SixFacing::state_from_face(face)
    Horizontal =>
      @genus.HorizontalFacing::from_player(player_pos, pos.x, pos.z).state()
    None => self.state
  }
}

///|
/// Empty-hand use changes only the orientation of a full cube, never its
/// occupied volume. Horizontal fronts face the player as on initial placement.
pub fn Block::reoriented(
  self : Block,
  face : @shape.FaceName,
  pos : @schema.BlockPos,
  player_pos : Array[Double],
) -> @schema.InternalID? {
  guard self.shape is Cube else { None }
  guard !(self.facing is Horizontal) || player_pos.length() >= 3 else { None }
  let state = self.facing_state(face, pos, player_pos)
  guard state != self.state else { None }
  Some(self.internal_id(state~))
}
