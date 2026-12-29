///|
priv struct FaceLighting {
  shade : Float
  alpha_scale : Float
  light : Byte
}

///|
/// Resolve visibility, shading and alpha together, including a transparent chunk-boundary
/// face: the model occlusion rules plus the boundary override.
fn face_lighting(
  chunk : PaddedChunk,
  model : @shape.Model,
  render_info : @shape.FaceSource,
  face : @shape.FaceGeom,
  render_block : @block.RenderBlock,
  x : Int32,
  y : Int32,
  z : Int32,
) -> FaceLighting? {
  let (nx, ny, nz) = face.normal
  let neighbor = chunk.block(x + nx, y + ny, z + nz)
  let visible = (model.face_visible)(render_info, face, @shape.FaceOcclusion::{
    neighbor_occludes: neighbor.block.occlusion_cull,
    same_block_cull: render_block.block.inter_cull &&
    render_block.internal_id == neighbor.internal_id,
  })
  let boundary_transparent = face.name.touches_chunk_boundary(
      x,
      y,
      z,
      chunk.size,
    ) &&
    !render_block.block.occlusion_cull
  guard visible || boundary_transparent else { None }
  Some({
    shade: @util.face_shade_scale(nx, ny, nz),
    light: chunk.light(x + nx, y + ny, z + nz),
    alpha_scale: if boundary_transparent && !visible {
      0.0F
    } else {
      1.0F
    },
  })
}

///|
/// Custom model faces sit inside the block, not on a shared voxel boundary.
fn model_lighting(shade : Float, light : Byte) -> FaceLighting {
  { shade, alpha_scale: 1.0F, light, }
}

///|
/// Keep sky and block light independent so changing daylight needs no remesh.
fn FaceLighting::push_colors(
  self : FaceLighting,
  target : Array[Float],
  count : Int32,
  tint : (Float, Float, Float, Float),
) -> Unit {
  let (tr, tg, tb, ta) = tint
  let r = self.shade * tr
  let g = self.shade * tg
  let b = self.shade * tb
  let a = ta * self.alpha_scale
  let sky = @util.light_level_scale(@util.sky_light(self.light))
  let torch = @util.light_level_scale(@util.block_light(self.light))
  for _ in 0..<count {
    target.push(r)
    target.push(g)
    target.push(b)
    target.push(a)
    target.push(sky)
    target.push(torch)
  }
}
