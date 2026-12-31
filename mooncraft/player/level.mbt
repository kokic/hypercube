///|
pub fn PlayerRuntime::seated_hip_height(self : PlayerRuntime) -> Double {
  // The axis of the four-pixel thigh sits two pixels above the bench.
  SKIFF_SEAT + 2.0 * self.entity_height / 32.0
}

///|
pub fn PlayerRuntime::eye_height(self : PlayerRuntime) -> Double {
  let eye = self.body_height() - 0.15
  if self.is_boating() {
    let standing_hip = 12.0 * self.entity_height / 32.0
    eye + self.seated_hip_height() - standing_hip
  } else {
    eye
  }
}
