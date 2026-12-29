///|
const REGION_MAX_VOLUME : Int32 = 32768

///|
fn ParseScope::take_region_corner(
  self : ParseScope,
) -> (Int32, Int32, Int32) raise CommandError {
  let half_x = @level.DESIGN_WORLD_X_SIZE / 2
  let half_z = @level.DESIGN_WORLD_Z_SIZE / 2
  let x = self.take_int(min=Some(-half_x), max=Some(half_x - 1))
  let y = self.take_int(
    min=Some(@level.DESIGN_MIN_Y + 1),
    max=Some(@level.DESIGN_MAX_Y),
  )
  let z = self.take_int(min=Some(-half_z), max=Some(half_z - 1))
  (x, y, z)
}

///|
fn ParseScope::take_region_block(
  self : ParseScope,
) -> @schema.InternalID raise CommandError {
  let name = self.take_string()
  guard @block.lookup_by_name(name) is Some(block) else {
    raise CommandError::UnknownBlock(name)
  }
  block.internal_id()
}

///|
fn parse_region(s : ParseScope) -> RegionEdit raise CommandError {
  let operation = s.take_string()
  let (x1, y1, z1) = s.take_region_corner()
  let (x2, y2, z2) = s.take_region_corner()
  let mode : RegionMode = match (operation, s.tokens.length() - s.pos) {
    (REGION_FILL, 1) => Fill
    (REGION_OUTLINE, 1) => Outline
    (REGION_REPLACE, 2) => Replace(s.take_region_block())
    _ =>
      raise CommandError::Argument(Failure::Failure("Invalid region arguments"))
  }
  let target = s.take_region_block()
  let min_x = x1.min(x2)
  let min_y = y1.min(y2)
  let min_z = z1.min(z2)
  let max_x = x1.max(x2)
  let max_y = y1.max(y2)
  let max_z = z1.max(z2)
  let volume = (max_x - min_x + 1) * (max_y - min_y + 1) * (max_z - min_z + 1)
  guard volume <= REGION_MAX_VOLUME else { raise CommandError::RegionTooLarge }
  { min_x, min_y, min_z, max_x, max_y, max_z, mode, target, }
}
