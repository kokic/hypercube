///|
priv struct PaneStrip {
  arm : HorizontalFacing?
  box : @shape.Box
}

///|
let pane_min : Float = 7.0F / 16

///|
let pane_max : Float = 9.0F / 16

///|
fn pane_strips(state : UInt32) -> Array[PaneStrip] {
  let lo = pane_min
  let hi = pane_max
  let strips : Array[PaneStrip] = [
    { arm: None, box: { min: [lo, 0, lo], max: [hi, 1, hi] } },
  ]
  for dir in horizontal_directions {
    guard (state & dir.connection_bit()) != 0 else { continue }
    let box : @shape.Box = match dir {
      PosX => { min: [hi, 0, lo], max: [1, 1, hi] }
      NegX => { min: [0, 0, lo], max: [lo, 1, hi] }
      PosZ => { min: [lo, 0, hi], max: [hi, 1, 1] }
      NegZ => { min: [lo, 0, 0], max: [hi, 1, lo] }
    }
    strips.push({ arm: Some(dir), box })
  }
  strips
}

///|
let pane_variants : Array[Array[PaneStrip]] = Array::makei(16, mask => {
  pane_strips(mask.reinterpret_as_uint())
})

///|
/// Coalesce collinear strips so a straight sheet has one continuous outline.
let pane_bounds : Array[Array[@shape.Box]] = pane_variants.map(strips => {
  let along_x = strips.any(strip => strip.arm is Some(PosX | NegX))
  let boxes = [strips[0].box]
  for strip in strips {
    guard strip.arm is Some(dir) else { continue }
    let box = strip.box
    if along_x && dir is (PosZ | NegZ) {
      boxes.push(box)
      continue
    }
    let line = boxes[0]
    boxes[0] = {
      min: [line.min[0].min(box.min[0]), 0, line.min[2].min(box.min[2])],
      max: [line.max[0].max(box.max[0]), 1, line.max[2].max(box.max[2])],
    }
  }
  boxes
})

///|
pub fn pane_boxes(state : UInt32) -> Array[@shape.Box] {
  pane_bounds[state.reinterpret_as_int()]
}

///|
fn PaneStrip::joins(self : PaneStrip, row : UInt32?) -> Bool {
  guard row is Some(state) else { false }
  match self.arm {
    None => true
    Some(dir) => (state & dir.connection_bit()) != 0
  }
}

///|
/// Only the outer shell is visible through glass. Adjacent rows can have
/// different branches, so remove a cap only over the matching strip.
fn PaneStrip::each_face(
  self : PaneStrip,
  info : @shape.FaceSource,
  visit : BoxFaceVisitor,
) -> Unit {
  let box = self.box
  let above = self.joins(info.above)
  let below = self.joins(info.below)
  let side = BoxPart::{ box, texture: PosX, shade: 1.0F, uv: None }
  let edge = { ..side, texture: @shape.FaceName::PosY }
  for face in @shape.faces {
    guard HorizontalFacing::from_face(face.name) is Some(dir) else {
      if (face.name is PosY && above) || (face.name is NegY && below) {
        continue
      }
      // The edge texture is a vertical two-texel strip. Turn the quad on Z runs.
      let rotate = self.arm is Some(PosZ | NegZ)
      let axis = if rotate { 2 } else { 0 }
      let uv = (pane_min, box.min[axis], pane_max, box.max[axis])
      visit({ ..edge, uv: Some(uv) }, face, rotate)
      continue
    }
    match self.arm {
      Some(arm) if arm.face().axis_index() == face.name.axis_index() => continue
      None => {
        guard (info.state & dir.connection_bit()) == 0 else { continue }
        let across = match dir {
          PosX | NegX =>
            HorizontalFacing::PosZ.connection_bit() | HorizontalFacing::NegZ.connection_bit()
          PosZ | NegZ =>
            HorizontalFacing::PosX.connection_bit() | HorizontalFacing::NegX.connection_bit()
        }
        if (info.state & across) == 0 {
          visit(edge, face, false)
          continue
        }
      }
      _ => ()
    }
    // Keep the glass highlights, but not its opaque one-texel frame where
    // two sheets meet. The edge layer closes the exposed ends instead.
    let (u0, _, u1, _) = side.face_uv(face.name)
    let uv = (
      u0.max(1.0F / 16),
      if below { 15.0F / 16 } else { 1.0F },
      u1.min(15.0F / 16),
      if above { 1.0F / 16 } else { 0.0F },
    )
    visit({ ..side, uv: Some(uv) }, face, false)
  }
}

///|
pub let pane_model : @shape.Model = box_surface_model((info, visit) => {
  for strip in pane_variants[info.state.reinterpret_as_int()] {
    strip.each_face(info, visit)
  }
})
