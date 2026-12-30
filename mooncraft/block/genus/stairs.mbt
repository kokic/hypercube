///|
pub(all) struct Stair {
  direction : HorizontalFacing
  is_inverted : Bool
}

///|
/// Preserve the original four upright states in the low two bits.
pub fn Stair::state(
  self : Stair,
  direction~ : HorizontalFacing = self.direction,
) -> UInt32 {
  direction.state() + (if self.is_inverted { 4U } else { 0U })
}

///|
pub fn Stair::unique_name(self : Stair, base : String) -> String {
  let upright = HorizontalFacing::unique_name(base, self.direction.state())
  if !self.is_inverted {
    upright
  } else if self.direction is PosX {
    "\{base}:inverted"
  } else {
    "\{upright}_inverted"
  }
}

///|
pub let stairs : Array[Stair] = {
  let variants : Array[Stair] = []
  for is_inverted in [false, true] {
    for direction in horizontal_directions {
      variants.push({ direction, is_inverted, })
    }
  }
  variants
}

///|
/// The thinner end faces the player. The back half fills the opposite tier.
fn Stair::parts(self : Stair) -> Array[BoxPart] {
  let slab = Slab::box(if self.is_inverted { 1 } else { 0 })
  let y = if self.is_inverted { 0.0F } else { 8.0F }
  let step = self.direction.box(0, 8, y, y + 8, 0, 16)
  [
    { box: slab, texture: PosY, shade: 1.0F, uv: None },
    { box: step, texture: PosY, shade: 1.0F, uv: None },
  ]
}

///|
let stairs_variants : Array[Array[BoxPart]] = stairs.map(Stair::parts)

///|
let stairs_bounds : Array[Array[@shape.Box]] = stairs_variants.map(part_bounds)

///|
pub fn stairs_boxes(state : UInt32) -> Array[@shape.Box] {
  stairs_bounds[state.reinterpret_as_int()]
}

///|
pub let stairs_model : @shape.Model = box_model(stairs_variants)
