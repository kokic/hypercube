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
/// Project in cell coordinates in the same winding as FaceGeom::corners_at.
fn gate_uv(box : @shape.Box, face : @shape.FaceName) -> @shape.UvRect {
  let lo = box.min
  let hi = box.max
  match face {
    PosX => (lo[2], 1.0F - lo[1], hi[2], 1.0F - hi[1])
    NegX => (1.0F - hi[2], 1.0F - lo[1], 1.0F - lo[2], 1.0F - hi[1])
    PosY => (1.0F - hi[2], lo[0], 1.0F - lo[2], hi[0])
    NegY => (lo[2], lo[0], hi[2], hi[0])
    PosZ => (1.0F - hi[0], 1.0F - lo[1], 1.0F - lo[0], 1.0F - hi[1])
    NegZ => (lo[0], 1.0F - lo[1], hi[0], 1.0F - hi[1])
  }
}

///|
fn each_gate_face(
  state : UInt32,
  visit : (@shape.Box, @shape.FaceGeom, Float) -> Unit,
) -> Unit {
  for box in fence_gate_boxes(state) {
    for face in @shape.faces {
      let (nx, ny, nz) = face.normal
      visit(box, face, @util.face_shade_scale(nx, ny, nz))
    }
  }
}

///|
fn emit_gate_mesh(
  info : @shape.FaceSource,
  bx : Float,
  by : Float,
  bz : Float,
  push_face : @shape.FaceEmitter,
  _push_face_rev : @shape.FaceEmitter,
) -> Bool {
  let layer = Float::from_int(info.faces.pos_x)
  each_gate_face(info.state, (box, face, shade) => {
    let lo = box.min
    let hi = box.max
    let (a, b, c, d) = face.corners_at(
      bx.to_int(),
      by.to_int(),
      bz.to_int(),
      custom_box=Some(((lo[0], lo[1], lo[2]), (hi[0], hi[1], hi[2]))),
    )
    push_face(
      a,
      b,
      c,
      d,
      face.normal,
      layer,
      gate_uv(box, face.name),
      false,
      shade,
    )
  })
  true
}

///|
fn emit_gate_colors(
  info : @shape.FaceSource,
  push_color : @shape.ColorEmitter,
) -> Bool {
  each_gate_face(info.state, (_, _, shade) => push_color(6, shade))
  true
}

///|
pub let fence_gate_model : @shape.Model = {
  ..default_model,
  emit_mesh: emit_gate_mesh,
  emit_colors: emit_gate_colors,
}
