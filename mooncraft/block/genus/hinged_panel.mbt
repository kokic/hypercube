///|
pub(all) struct HingedPanel {
  direction : HorizontalFacing
  is_open : Bool
}

///|
/// Closed states use the horizontal placement protocol unchanged.
pub fn HingedPanel::state(
  self : HingedPanel,
  direction~ : HorizontalFacing = self.direction,
) -> UInt32 {
  direction.state() + (if self.is_open { 4U } else { 0U })
}

///|
pub fn HingedPanel::unique_name(self : HingedPanel, base : String) -> String {
  let closed = HorizontalFacing::unique_name(base, self.direction.state())
  if !self.is_open {
    closed
  } else if self.direction is PosX {
    "\{base}:open"
  } else {
    "\{closed}_open"
  }
}

///|
pub let hinged_panels : Array[HingedPanel] = {
  let variants : Array[HingedPanel] = []
  for is_open in [false, true] {
    for direction in horizontal_directions {
      variants.push({ direction, is_open, })
    }
  }
  variants
}
