///|
fn hex_nibble(unit : UInt16) -> Int32 {
  let zero : UInt16 = '0'
  let nine : UInt16 = '9'
  let lower_a : UInt16 = 'a'
  let lower_f : UInt16 = 'f'
  let upper_a : UInt16 = 'A'
  let upper_f : UInt16 = 'F'
  if unit >= zero && unit <= nine {
    unit.to_int() - zero.to_int()
  } else if unit >= lower_a && unit <= lower_f {
    10 + unit.to_int() - lower_a.to_int()
  } else if unit >= upper_a && unit <= upper_f {
    10 + unit.to_int() - upper_a.to_int()
  } else {
    panic()
  }
}

///|
fn hex_byte(hex : String, i : Int32) -> Int32 {
  let hi = hex_nibble(hex[i])
  let lo = hex_nibble(hex[i + 1])
  (hi << 4) | lo
}

///|
fn byte_to_unit(v : Int32) -> Float {
  Float::from_int(v) / 255.0F
}

///|
/// Parse `#RRGGBBAA`, `RRGGBBAA`, `#RRGGBB`, or `RRGGBB` to normalized RGBA.
/// Panics when the string format is invalid.
pub fn rgba(hex : String) -> Rgba {
  // STATUS: COMPLETE - intended for trusted asset/config literals, not user
  // input. Add a Result-returning parser before exposing it to runtime input.
  let hash : UInt16 = '#'
  let offset = if hex.length() > 0 && hex[0] == hash { 1 } else { 0 }
  let payload_len = hex.length() - offset
  if payload_len != 6 && payload_len != 8 {
    panic()
  }
  let r = hex_byte(hex, offset)
  let g = hex_byte(hex, offset + 2)
  let b = hex_byte(hex, offset + 4)
  let a = if payload_len == 8 { hex_byte(hex, offset + 6) } else { 255 }
  (byte_to_unit(r), byte_to_unit(g), byte_to_unit(b), byte_to_unit(a))
}
