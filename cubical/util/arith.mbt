///|
/// Floor division that matches chunk addressing for negative coordinates.
pub fn floor_div(n : Int32, d : Int32) -> Int32 {
  let q = n / d
  let r = n % d
  guard !(r == 0 || (r > 0) == (d > 0)) else { q }
  q - 1
}
