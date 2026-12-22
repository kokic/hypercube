///|
fn box_face_corners(
  face : FaceName,
  min : (Float, Float, Float),
  max : (Float, Float, Float),
) -> (
  (Float, Float, Float),
  (Float, Float, Float),
  (Float, Float, Float),
  (Float, Float, Float),
) {
  let (x0, y0, z0) = min
  let (x1, y1, z1) = max
  match face {
    FaceName::PosX => ((x1, y0, z0), (x1, y0, z1), (x1, y1, z1), (x1, y1, z0))
    FaceName::NegX => ((x0, y0, z1), (x0, y0, z0), (x0, y1, z0), (x0, y1, z1))
    FaceName::PosY => ((x0, y1, z1), (x0, y1, z0), (x1, y1, z0), (x1, y1, z1))
    FaceName::NegY => ((x0, y0, z0), (x0, y0, z1), (x1, y0, z1), (x1, y0, z0))
    FaceName::PosZ => ((x1, y0, z1), (x0, y0, z1), (x0, y1, z1), (x1, y1, z1))
    FaceName::NegZ => ((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0))
  }
}

///|
/// Four clockwise face corners translated into world space. An optional local
/// box supports non-unit shapes without changing face orientation or winding.
pub fn FaceGeom::corners_at(
  face : FaceGeom,
  x : Int32,
  y : Int32,
  z : Int32,
  custom_box~ : ((Float, Float, Float), (Float, Float, Float))? = None,
) -> (
  (Float, Float, Float),
  (Float, Float, Float),
  (Float, Float, Float),
  (Float, Float, Float),
) {
  if custom_box is Some((min, max)) {
    let (a, b, c, d) = box_face_corners(face.name, min, max)
    let (ax, ay, az) = a
    let (bx, by, bz) = b
    let (cx, cy, cz) = c
    let (dx, dy, dz) = d
    let ox = Float::from_int(x)
    let oy = Float::from_int(y)
    let oz = Float::from_int(z)
    (
      (ax + ox, ay + oy, az + oz),
      (bx + ox, by + oy, bz + oz),
      (cx + ox, cy + oy, cz + oz),
      (dx + ox, dy + oy, dz + oz),
    )
  } else {
    let a = face.corners[0]
    let b = face.corners[1]
    let c = face.corners[2]
    let d = face.corners[3]
    let (ax, ay, az) = a
    let (bx, by, bz) = b
    let (cx, cy, cz) = c
    let (dx, dy, dz) = d
    (
      (
        Float::from_int(ax + x),
        Float::from_int(ay + y),
        Float::from_int(az + z),
      ),
      (
        Float::from_int(bx + x),
        Float::from_int(by + y),
        Float::from_int(bz + z),
      ),
      (
        Float::from_int(cx + x),
        Float::from_int(cy + y),
        Float::from_int(cz + z),
      ),
      (
        Float::from_int(dx + x),
        Float::from_int(dy + y),
        Float::from_int(dz + z),
      ),
    )
  }
}
