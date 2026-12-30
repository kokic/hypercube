///|
priv struct BoxPart {
  box : @shape.Box
  texture : @shape.FaceName
  shade : Float
  uv : @shape.UvRect?
}

///|
/// Rotate a box authored in sixteenths with its front towards +X.
fn HorizontalFacing::box(
  self : HorizontalFacing,
  x0 : Float,
  x1 : Float,
  y0 : Float,
  y1 : Float,
  z0 : Float,
  z1 : Float,
) -> @shape.Box {
  let (x0, x1, z0, z1) = match self {
    PosX => (x0, x1, z0, z1)
    NegX => (16.0F - x1, 16.0F - x0, 16.0F - z1, 16.0F - z0)
    PosZ => (16.0F - z1, 16.0F - z0, x0, x1)
    NegZ => (z0, z1, 16.0F - x1, 16.0F - x0)
  }
  {
    min: [x0 / 16, y0 / 16, z0 / 16],
    max: [x1 / 16, y1 / 16, z1 / 16],
  }
}

///|
fn part_bounds(parts : Array[BoxPart]) -> Array[@shape.Box] {
  parts.map(part => part.box)
}

///|
/// Project in cell coordinates in the same winding as FaceGeom::corners_at.
fn BoxPart::face_uv(self : BoxPart, face : @shape.FaceName) -> @shape.UvRect {
  if self.uv is Some(rect) {
    return rect
  }
  let lo = self.box.min
  let hi = self.box.max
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
type BoxFaceVisitor = (BoxPart, @shape.FaceGeom, Bool) -> Unit

///|
fn box_model(variants : Array[Array[BoxPart]]) -> @shape.Model {
  box_surface_model((info, visit) => {
    for part in variants[info.state.reinterpret_as_int()] {
      for face in @shape.faces {
        visit(part, face, false)
      }
    }
  })
}

///|
fn box_surface_model(
  each_face : (@shape.FaceSource, BoxFaceVisitor) -> Unit,
) -> @shape.Model {
  fn shade(part : BoxPart, face : @shape.FaceGeom) -> Float {
    let (nx, ny, nz) = face.normal
    part.shade * @util.face_shade_scale(nx, ny, nz)
  }

  {
    ..default_model,
    emit_mesh: fn(info, bx, by, bz, push_face, _push_face_rev) {
      each_face(info, (part, face, rotate) => {
        let layer = Float::from_int(face_layer_default(info, part.texture))
        let box = part.box
        let lo = box.min
        let hi = box.max
        let (a, b, c, d) = face.corners_at(
          bx.to_int(),
          by.to_int(),
          bz.to_int(),
          custom_box=Some(((lo[0], lo[1], lo[2]), (hi[0], hi[1], hi[2]))),
        )
        let uv = part.face_uv(face.name)
        let color = shade(part, face)
        if rotate {
          push_face(b, c, d, a, face.normal, layer, uv, false, color)
        } else {
          push_face(a, b, c, d, face.normal, layer, uv, false, color)
        }
      })
      true
    },
    emit_colors: fn(info, push_color) {
      each_face(info, (part, face, _) => push_color(6, shade(part, face)))
      true
    },
  }
}
