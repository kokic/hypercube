///|
/// Each launch owns an independent scene; no global mc* browser state.
#export_name("createScene")
pub fn launch() -> @voxel.World {
  create_scene()
}

///|
#export_name("takeMeshUpdates")
pub fn take_mesh_updates(world : @voxel.World) -> Array[@voxel.ChunkMesh] {
  world.take_mesh_updates()
}

///|
#export_name("createSolidProgram")
pub fn create_solid_program(
  gl : @webgl.WebGLRenderingContext,
) -> @webgl.WebGLProgram {
  try! @shader.link_program(
    gl, @shader.solid_vertex_shader, @shader.solid_fragment_shader,
  )
}

///|
#export_name("cameraMatrix")
pub fn camera_matrix(eye : Array[Double], aspect : Double) -> @ffi.Float32Array {
  let projection = @camera.mat4_perspective(
    @camera.mat4_create(),
    0.85,
    aspect,
    0.1,
    250.0,
  )
  let view = @camera.mat4_look_at(@camera.mat4_create(), eye, [0.0, 1.0, 0.0], [
    0.0, 1.0, 0.0,
  ])
  @camera.mat4_mul(@camera.mat4_create(), projection, view)
}
