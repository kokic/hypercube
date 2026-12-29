///|
struct GltfPose {
  node_targets : Map[String, Int32]
  translations : Array[Array[Double]]
  rotations : Array[Array[Double]]
  scales : Array[Array[Double]]
}

///|
priv struct GltfAnimationBlend {
  duration : Double
  mut current : GltfPose?
  mut transition : (GltfPose, Double)?
}

///|
pub struct GltfPrimitiveInstance {
  mesh : @webgpu.Mesh
  material_index : Int32
  center_x : Float
  center_y : Float
  center_z : Float
}
