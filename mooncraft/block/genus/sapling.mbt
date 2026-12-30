///|
const SAPLING_INSET : Float = 0.125F

///|
pub fn sapling_boxes(_state : UInt32) -> Array[@shape.Box] {
  let end = 1.0F - SAPLING_INSET
  [
    @shape.Box::{
      min: [SAPLING_INSET, 0.0F, SAPLING_INSET],
      max: [end, 15.0F / 16, end],
    },
  ]
}

///|
fn emit_sapling_mesh(
  info : @shape.FaceSource,
  bx : Float,
  by : Float,
  bz : Float,
  push_face : @shape.FaceEmitter,
  push_face_rev : @shape.FaceEmitter,
) -> Bool {
  let layer = Float::from_int(info.faces.pos_x)
  let uv = uv_rect_default(info, PosX)
  let x0 = bx + SAPLING_INSET
  let x1 = bx + 1.0F - SAPLING_INSET
  let z0 = bz + SAPLING_INSET
  let z1 = bz + 1.0F - SAPLING_INSET
  fn plane(left : Float, right : Float, nx : Int32) -> Unit {
    let a = (x0, by, left)
    let b = (x1, by, right)
    let c = (x1, by + 1.0F, right)
    let d = (x0, by + 1.0F, left)
    push_face(a, b, c, d, (nx, 0, -1), layer, uv, true, 1.0F)
    push_face_rev(a, b, c, d, (-nx, 0, 1), layer, uv, true, 1.0F)
  }

  plane(z0, z1, 1)
  plane(z1, z0, -1)
  true
}

///|
fn emit_sapling_colors(
  _info : @shape.FaceSource,
  push_color : @shape.ColorEmitter,
) -> Bool {
  // Relighting must cover both sides of both planes in the existing mesh.
  push_color(2 * 2 * 6, 1.0F)
  true
}

///|
pub let sapling_model : @shape.Model = {
  ..default_model,
  emit_mesh: emit_sapling_mesh,
  emit_colors: emit_sapling_colors,
}
