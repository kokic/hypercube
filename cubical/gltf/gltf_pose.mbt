///|
pub fn GltfPose::local_matrix(
  self : GltfPose,
  name : String,
) -> @ffi.Float32Array? {
  guard self.node_targets.get(name) is Some(index) && index >= 0 else {
    return None
  }
  Some(
    @camera.mat4_from_trs(
      @camera.mat4_create(),
      self.translations[index],
      self.rotations[index],
      self.scales[index],
    ),
  )
}

///|
/// Apply one rigid rotation in parent space to joints sharing a pivot.
/// Pre-multiplying also rotates the sampled offsets between the joints.
pub fn GltfPose::rotate_about(
  self : GltfPose,
  joint : String,
  siblings : Array[String],
  pivot : Array[Double],
  rotation : Array[Double],
) -> Unit {
  let transform = @camera.mat4_from_trs(
    @camera.mat4_create(),
    pivot,
    rotation,
    [1.0, 1.0, 1.0],
  )
  fn rotate(name : String) -> Unit {
    guard self.node_targets.get(name) is Some(index) && index >= 0 else {
      return
    }
    let t = self.translations[index]
    let q = self.rotations[index]
    let relative = [t[0] - pivot[0], t[1] - pivot[1], t[2] - pivot[2]]
    ignore(@camera.transform_point(t, transform, relative))
    ignore(@camera.quat_mul(q, rotation, q))
  }
  rotate(joint)
  siblings.each(rotate)
}
