///|
/// A door occupies two cells of one column. Both IDs are derived from the
/// same panel, so a different facing, hinge or open state is not its mate.
pub struct DoorPair {
  lower : @schema.InternalID
  upper : @schema.InternalID
  is_upper : Bool
  priv panel : @genus.Door
}

///|
fn DoorPair::new(block_id : UInt32, panel : @genus.Door) -> DoorPair {
  let lower = { ..panel, is_upper: false, }
  let upper = { ..panel, is_upper: true, }
  {
    lower: @schema.encode_variant(block_id, lower.state()),
    upper: @schema.encode_variant(block_id, upper.state()),
    is_upper: panel.is_upper,
    panel,
  }
}

///|
pub fn Block::door_pair(self : Block) -> DoorPair? {
  guard self.shape is Door(panel) else { None }
  Some(DoorPair::new(self.id, panel))
}

///|
pub fn door_pair(id : @schema.InternalID) -> DoorPair? {
  lookup_by_internal_id(id).bind(Block::door_pair)
}

///|
pub fn DoorPair::other_y(self : DoorPair, y : Int32) -> Int32 {
  if self.is_upper { y - 1 } else { y + 1 }
}

///|
pub fn DoorPair::matches(self : DoorPair, other : DoorPair) -> Bool {
  self.is_upper != other.is_upper && self.lower == other.lower
}

///|
pub fn DoorPair::toggled(self : DoorPair) -> DoorPair {
  let panel = self.panel
  DoorPair::new(@schema.decode_block_id(self.lower), {
    ..panel,
    is_open: !panel.is_open,
  })
}
