///|
pub fn dispose_gltf_primitives(
  gpu : @webgpu.RenderContext,
  prims : Array[GltfPrimitiveInstance],
) -> Unit {
  for prim in prims {
    gpu.release_mesh(prim.mesh)
  }
}
