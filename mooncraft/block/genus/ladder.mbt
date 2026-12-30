///|
priv struct LadderGeometry {
  front : @shape.FaceGeom
  boxes : Array[@shape.Box]
}

///|
let ladder_depth : Float = 2.0F / 16

///|
let ladder_variants : ReadOnlyArray[LadderGeometry] = horizontal_directions.map(
  direction => {
    let inset = 1.0F - ladder_depth
    let box : @shape.Box = match direction {
      PosX => { min: [0, 0, 0], max: [ladder_depth, 1, 1] }
      NegX => { min: [inset, 0, 0], max: [1, 1, 1] }
      PosZ => { min: [0, 0, 0], max: [1, 1, ladder_depth] }
      NegZ => { min: [0, 0, inset], max: [1, 1, 1] }
    }
    { front: face_geom_by_name(direction.face()), boxes: [box] }
  },
)

///|
pub fn ladder_boxes(state : UInt32) -> Array[@shape.Box] {
  ladder_variants[state.reinterpret_as_int()].boxes
}

///|
pub let ladder_model : @shape.Model = {
  ..default_model,
  emit_mesh: fn(info, bx, by, bz, push_face, push_face_rev) {
    let variant = ladder_variants[info.state.reinterpret_as_int()]
    let face = variant.front
    let box = variant.boxes[0]
    let lo = box.min
    let hi = box.max
    let (a, b, c, d) = face.corners_at(
      bx.to_int(),
      by.to_int(),
      bz.to_int(),
      custom_box=Some(((lo[0], lo[1], lo[2]), (hi[0], hi[1], hi[2]))),
    )
    // Each upright face starts at its lower right when viewed from outside.
    let uv = uv_rect_with_flips(true, true)
    let layer = Float::from_int(info.faces.pos_x)
    push_face(a, b, c, d, face.normal, layer, uv, false, 1.0F)
    push_face_rev(a, b, c, d, dir_neg(face.normal), layer, uv, false, 1.0F)
    true
  },
  emit_colors: fn(_info, push_color) {
    push_color(12, 1.0F)
    true
  },
}
