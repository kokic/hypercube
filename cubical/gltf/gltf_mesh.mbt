///|
pub fn build_gltf_primitive(
  gpu : @webgpu.RenderContext,
  pos : @ffi.Float32Array,
  normal : @ffi.Float32Array,
  uv0 : @ffi.Float32Array,
  indices : FixedArray[UInt32]?,
  material_index : Int32,
) -> GltfPrimitiveInstance {
  let vertex_count = pos.length() / 3
  // Build normals.
  let normals = if normal.length() == vertex_count * 3 {
    normal
  } else {
    let out = @ffi.Float32Array::new(vertex_count * 3)
    let out_vals = out.values()
    for i in 0..<vertex_count {
      out_vals[i * 3 + 1] = 1.0
    }
    out
  }
  // Build UVs.
  let uvs = if uv0.length() == vertex_count * 2 {
    uv0
  } else {
    @ffi.Float32Array::new(vertex_count * 2)
  }
  let mesh = gpu.create_mesh(pos, normals, uvs, indices.unwrap_or([]))

  let pos_vals = pos.values()
  let mut cx_f = 0.0F
  let mut cy_f = 0.0F
  let mut cz_f = 0.0F
  for i in 0..<vertex_count {
    let i3 = i * 3
    cx_f += Float::from_double(pos_vals[i3])
    cy_f += Float::from_double(pos_vals[i3 + 1])
    cz_f += Float::from_double(pos_vals[i3 + 2])
  }
  let vc = if vertex_count > 0 { vertex_count } else { 1 }
  let inv_n = 1.0F / Float::from_int(vc)
  {
    mesh,
    material_index,
    center_x: cx_f * inv_n,
    center_y: cy_f * inv_n,
    center_z: cz_f * inv_n,
  }
}
