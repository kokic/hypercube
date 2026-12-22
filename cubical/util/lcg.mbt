///|
/// Linear Congruential Generator
pub struct LCG {
  priv mut seed : UInt32
}

///|
pub fn LCG::LCG(seed~ : UInt32 = @env.now().to_uint()) -> LCG {
  LCG::{ seed, }
}

///|
pub fn LCG::next(self : LCG, modulus? : UInt32) -> UInt32 {
  self.seed = 48271 * self.seed + 57
  modulus.map_or(self.seed, m => self.seed % m)
}
