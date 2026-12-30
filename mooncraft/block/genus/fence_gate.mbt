///|
pub(all) struct FenceGate {
  direction : HorizontalFacing
  is_open : Bool
}

///|
/// Closed states use the horizontal placement protocol unchanged.
pub fn FenceGate::state(
  self : FenceGate,
  direction~ : HorizontalFacing = self.direction,
) -> UInt32 {
  direction.state() + (if self.is_open { 4U } else { 0U })
}

///|
pub fn FenceGate::unique_name(self : FenceGate, base : String) -> String {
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
pub let fence_gates : Array[FenceGate] = {
  let variants : Array[FenceGate] = []
  for is_open in [false, true] {
    for direction in [HorizontalFacing::PosX, NegX, PosZ, NegZ] {
      variants.push({ direction, is_open, })
    }
  }
  variants
}

///|
/// Model in sixteenths facing +X. Each leaf spans six pixels from its
/// post to the latch. Opening folds it away from the front into the two
/// outer strips, leaving the full twelve-pixel gap between the posts.
fn FenceGate::boxes(self : FenceGate) -> Array[@shape.Box] {
  let parts : Array[@shape.Box] = []
  for right in [false, true] {
    fn part(
      x0 : Float,
      x1 : Float,
      y0 : Float,
      y1 : Float,
      z0 : Float,
      z1 : Float,
    ) -> Unit {
      let left = if right { 16.0F - z1 } else { z0 }
      let right_edge = if right { 16.0F - z0 } else { z1 }
      let (x0, x1, z0, z1) = match self.direction {
        PosX => (x0, x1, left, right_edge)
        NegX => (16.0F - x1, 16.0F - x0, left, right_edge)
        PosZ => (left, right_edge, x0, x1)
        NegZ => (left, right_edge, 16.0F - x1, 16.0F - x0)
      }
      parts.push({
        min: [x0 / 16, y0 / 16, z0 / 16],
        max: [x1 / 16, y1 / 16, z1 / 16],
      })
    }

    fn leaf(start : Float, end : Float, bottom : Float, top : Float) -> Unit {
      if self.is_open {
        part(6.0F - end, 6.0F - start, bottom, top, 0, 2)
      } else {
        part(7, 9, bottom, top, 2.0F + start, 2.0F + end)
      }
    }

    part(6, 10, 0, 16, 0, 2)
    leaf(0, 4, 3, 6)
    leaf(0, 4, 11, 14)
    leaf(4, 5, 2, 15)
    leaf(5, 6, 7, 10)
  }
  parts
}

///|
let gate_parts : Array[Array[@shape.Box]] = fence_gates.map(FenceGate::boxes)

///|
pub fn fence_gate_boxes(state : UInt32) -> Array[@shape.Box] {
  gate_parts[state.reinterpret_as_int()]
}

///|
pub let fence_gate_model : @shape.Model = box_model(
  gate_parts.map(boxes => {
    boxes.map(box => { box, texture: PosX, shade: 1.0F, uv: None })
  }),
)
