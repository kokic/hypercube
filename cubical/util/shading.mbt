///|
/// Face-based shade factor for axis-aligned block faces.
pub fn face_shade_scale(nx : Int32, ny : Int32, nz : Int32) -> Float {
  if nz != 0 {
    0.84F
  } else if nx != 0 {
    0.72F
  } else if ny == -1 {
    0.62F
  } else {
    1.0F
  }
}

///|
/// Keep both light sources in one voxel byte until daylight is applied.
pub fn pack_light(sky : Int, torch : Int) -> Byte {
  ((torch << 4) | sky).to_byte()
}

///|
pub fn sky_light(light : Byte) -> Int {
  light.to_int() & 15
}

///|
pub fn block_light(light : Byte) -> Int {
  light.to_int() >> 4
}

///|
let light_level_scale_table : Array[Float] = {
  let out : Array[Float] = []
  for i in 0..<16 {
    let exp = Float::from_int(15 - i)
    out.push(@math.powf(0.9F, exp))
  }
  out
}

///|
/// Lift darkness without flattening low-light gradients.
/// 0.0 keeps the original curve, higher values brighten shadows.
const LIGHT_LIFT_BASE : Float = 0.18F

///|
/// Convert a block light level (0-15) to a scalar multiplier.
pub fn light_level_scale(level : Int32) -> Float {
  let idx = if level < 0 { 0 } else if level > 15 { 15 } else { level }
  let raw = light_level_scale_table[idx]
  LIGHT_LIFT_BASE + (1.0F - LIGHT_LIFT_BASE) * raw
}
