///|
#external
pub type RenderContext

///|
#external
pub type Texture

///|
#external
pub type Mesh

///|
pub extern "js" fn RenderContext::create_mesh(
  self : RenderContext,
  positions : @ffi.Float32Array,
  normals : @ffi.Float32Array,
  uvs : @ffi.Float32Array,
  indices : FixedArray[UInt32],
) -> Mesh =
  #| (gpu, positions, normals, uvs, indices) => gpu.createGltfMesh(positions, normals, uvs, indices)

///|
pub extern "js" fn RenderContext::release_mesh(
  self : RenderContext,
  mesh : Mesh,
) -> Unit =
  #| (gpu, mesh) => gpu.releaseMesh(mesh)

///|
pub extern "js" fn RenderContext::is_disposed(self : RenderContext) -> Bool =
  #| (gpu) => gpu.disposed
