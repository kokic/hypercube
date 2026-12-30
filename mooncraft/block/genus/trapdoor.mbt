///|
priv struct TrapdoorFace {
  part : BoxPart
  face : @shape.FaceGeom
  rotate : Bool
}

///|
priv struct TrapdoorGeometry {
  boxes : Array[@shape.Box]
  faces : Array[TrapdoorFace]
}

///|
fn HingedPanel::trapdoor(self : HingedPanel) -> TrapdoorGeometry {
  let boxes : Array[@shape.Box] = if self.is_open {
    ladder_boxes(self.direction.state())
  } else {
    [{ min: [0, 1.0F - ladder_depth, 0], max: [1, 1, 1] }]
  }
  let body = boxes[0]
  let front = face_geom_by_name(
    if self.is_open { self.direction.face() } else { PosY },
  )
  let back = face_geom_by_name(opposite_face_name(front.name))
  let faces : Array[TrapdoorFace] = []
  let edge = BoxPart::{ box: body, texture: PosX, shade: 0.8F, uv: None }
  for face in @shape.faces {
    if face.name.axis_index() != front.name.axis_index() {
      faces.push({ part: edge, face, rotate: false })
    }
  }

  // U runs along the hinge, V from the hinge to the pull. Turning down
  // through the shaft puts the former top face towards the climber.
  let reverse_u = self.direction is (NegX | PosZ)
  let reverse_v = self.is_open || self.direction is (NegX | NegZ)
  let rotate = !self.is_open && self.direction is (PosZ | NegZ)
  fn tile(
    left : Float,
    right : Float,
    start : Float,
    end : Float,
    shade : Float,
  ) -> Unit {
    let u0 = left / 16
    let u1 = right / 16
    let v0 = start / 16
    let v1 = end / 16
    let a = if reverse_u { 1.0F - u1 } else { u0 }
    let b = if reverse_u { 1.0F - u0 } else { u1 }
    let c = if reverse_v { 1.0F - v1 } else { v0 }
    let d = if reverse_v { 1.0F - v0 } else { v1 }
    let lo = body.min
    let hi = body.max
    let box : @shape.Box = match (self.is_open, self.direction) {
      (true, PosX | NegX) => { min: [lo[0], c, a], max: [hi[0], d, b] }
      (true, PosZ | NegZ) => { min: [a, c, lo[2]], max: [b, d, hi[2]] }
      (false, PosX | NegX) => { min: [c, lo[1], a], max: [d, hi[1], b] }
      (false, PosZ | NegZ) => { min: [a, lo[1], c], max: [b, hi[1], d] }
    }
    let uv = if reverse_v { (u0, v1, u1, v0) } else { (u1, v0, u0, v1) }
    let part = BoxPart::{ box, texture: PosX, shade, uv: Some(uv) }
    faces.push({ part, face: front, rotate })
    // Opposite faces reverse the first edge, or the second after a quarter turn.
    let (s0, t0, s1, t1) = uv
    let back_uv = if rotate { (s0, t1, s1, t0) } else { (s1, t0, s0, t1) }
    faces.push({ part: { ..part, uv: Some(back_uv) }, face: back, rotate })
  }

  // Inlay both straps and a square pull in the planking, without overlays.
  tile(0, 2, 0, 6, 1)
  tile(5, 11, 0, 6, 1)
  tile(14, 16, 0, 6, 1)
  for u in [2.0F, 11.0F] {
    tile(u, u + 3, 0, 1, 0.28F)
    tile(u, u + 3, 1, 5, 0.52F)
    tile(u, u + 3, 5, 6, 0.35F)
  }
  tile(0, 16, 6, 11, 1)
  tile(0, 6, 11, 15, 1)
  tile(10, 16, 11, 15, 1)
  tile(6, 10, 11, 12, 0.36F)
  tile(6, 7, 12, 14, 0.46F)
  tile(7, 9, 12, 14, 0.85F)
  tile(9, 10, 12, 14, 0.46F)
  tile(6, 10, 14, 15, 0.28F)
  tile(0, 16, 15, 16, 1)
  { boxes, faces }
}

///|
let trapdoors : Array[TrapdoorGeometry] = hinged_panels.map(HingedPanel::trapdoor)

///|
pub fn trapdoor_boxes(state : UInt32) -> Array[@shape.Box] {
  trapdoors[state.reinterpret_as_int()].boxes
}

///|
pub let trapdoor_model : @shape.Model = box_surface_model((info, visit) => {
  for surface in trapdoors[info.state.reinterpret_as_int()].faces {
    visit(surface.part, surface.face, surface.rotate)
  }
})
