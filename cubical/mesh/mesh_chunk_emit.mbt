///|
let face_uvs_base : Array[(Float, Float)] = [
  (0, 0),
  (1, 0),
  (1, 1),
  (0, 0),
  (1, 1),
  (0, 1),
]

///|
let face_uvs_rot90 : Array[(Float, Float)] = face_uvs_base.map(uv => {
  let (u, v) = uv
  (v, 1.0F - u)
})

///|
let face_uvs_rev : Array[(Float, Float)] = [
  (0, 0),
  (1, 1),
  (1, 0),
  (0, 0),
  (0, 1),
  (1, 1),
]

///|
/// The vertex arrays a builder writes into. `normals` is `Some` when the
/// builder emits flat per-face normals alongside the geometry.
priv struct MeshFaceArrays {
  positions : Array[Float]
  uvs : Array[Float]
  layers : Array[Float]
  colors : Array[Float]
  normals : Array[Float]?
}

///|
fn flip_uv_for(face : @shape.FaceName) -> Bool {
  match face {
    @shape.FaceName::PosX
    | @shape.FaceName::NegX
    | @shape.FaceName::PosZ
    | @shape.FaceName::NegZ => true
    _ => false
  }
}

///|
/// Emit one quad (6 vertices) into the target arrays.
fn emit_face_vertices(
  arrays : MeshFaceArrays,
  face_normal : (Int32, Int32, Int32),
  verts : Array[(Float, Float, Float)],
  uv_base : Array[(Float, Float)],
  uv_rect : (Float, Float, Float, Float),
  flip_v : Bool,
  layer_f : Float,
  tint : (Float, Float, Float, Float),
  lighting : FaceLighting,
) -> Unit {
  let (u0, v0, u1, v1) = uv_rect
  let (nx, ny, nz) = face_normal
  lighting.push_colors(arrays.colors, 6, tint)
  for i in 0..<6 {
    let (vx, vy, vz) = verts[i]
    arrays.positions.push(vx)
    arrays.positions.push(vy)
    arrays.positions.push(vz)
    if arrays.normals is Some(normals) {
      normals.push(Float::from_int(nx))
      normals.push(Float::from_int(ny))
      normals.push(Float::from_int(nz))
    }
    let (bu, bv) = uv_base[i]
    let v = if flip_v { 1.0F - bv } else { bv }
    let u = u0 + bu * (u1 - u0)
    let v2 = v0 + v * (v1 - v0)
    arrays.uvs.push(u)
    arrays.uvs.push(v2)
    arrays.layers.push(layer_f)
  }
}

///|
fn emit_reversed_face(
  arrays : MeshFaceArrays,
  a : (Float, Float, Float),
  b : (Float, Float, Float),
  c : (Float, Float, Float),
  d : (Float, Float, Float),
  normal : (Int32, Int32, Int32),
  uv_rect : (Float, Float, Float, Float),
  flip_v : Bool,
  layer_f : Float,
  tint : (Float, Float, Float, Float),
  lighting : FaceLighting,
) -> Unit {
  emit_face_vertices(
    arrays,
    normal,
    [a, c, b, a, d, c],
    face_uvs_rev,
    uv_rect,
    flip_v,
    layer_f,
    tint,
    lighting,
  )
}

///|
fn emit_forward_face(
  arrays : MeshFaceArrays,
  rotate_uv : Bool,
  a : (Float, Float, Float),
  b : (Float, Float, Float),
  c : (Float, Float, Float),
  d : (Float, Float, Float),
  normal : (Int32, Int32, Int32),
  uv_rect : (Float, Float, Float, Float),
  flip_v : Bool,
  layer_f : Float,
  tint : (Float, Float, Float, Float),
  lighting : FaceLighting,
) -> Unit {
  let uv_base = if rotate_uv { face_uvs_rot90 } else { face_uvs_base }
  emit_face_vertices(
    arrays,
    normal,
    [a, b, c, a, c, d],
    uv_base,
    uv_rect,
    flip_v,
    layer_f,
    tint,
    lighting,
  )
}

///|
/// Geometry and recoloring must resolve the same model from the section's
/// one-cell padding. A surface can change without changing the shape.
fn PaddedChunk::face_source(
  self : PaddedChunk,
  render : @block.RenderBlock,
  x : Int32,
  y : Int32,
  z : Int32,
) -> @shape.FaceSource {
  fn neighbor(height : Int32, face : @shape.FaceName) -> UInt32 {
    let (dx, dy, dz) = face.normal()
    self.block(x + dx, height + dy, z + dz).internal_id
  }
  let faces = match render.neighbor_faces {
    None => render.faces
    Some(select) => select(face => neighbor(y, face))
  }
  guard render.block.geometry is Connected(resolve) else {
    return { faces, state: render.block.state, above: None, below: None }
  }
  fn row(height : Int32) -> UInt32 {
    resolve(face => neighbor(height, face))
  }
  fn adjoining(height : Int32) -> UInt32? {
    guard render.block.inter_cull &&
      self.block(x, height, z).internal_id == render.internal_id else { None }
    Some(row(height))
  }
  { faces, state: row(y), above: adjoining(y + 1), below: adjoining(y - 1) }
}

///|
/// Emit custom model geometry or the visible faces of a block.
fn emit_model_faces(
  chunk : PaddedChunk,
  arrays : MeshFaceArrays,
  render_block : @block.RenderBlock,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Unit {
  let model = render_block.block.model
  let render_info = chunk.face_source(render_block, x, y, z)
  let bx = Float::from_int(x)
  let by = Float::from_int(y)
  let bz = Float::from_int(z)
  let tint = render_block.block.tint
  let emit_face = (
    a : (Float, Float, Float),
    b : (Float, Float, Float),
    c : (Float, Float, Float),
    d : (Float, Float, Float),
    normal : (Int32, Int32, Int32),
    layer_f : Float,
    uv_rect : (Float, Float, Float, Float),
    flip_v : Bool,
    shade : Float,
  ) => {
    emit_forward_face(
      arrays,
      false,
      a,
      b,
      c,
      d,
      normal,
      uv_rect,
      flip_v,
      layer_f,
      tint,
      model_lighting(shade, chunk.light(x, y, z)),
    )
  }
  let emit_face_rev = (
    a : (Float, Float, Float),
    b : (Float, Float, Float),
    c : (Float, Float, Float),
    d : (Float, Float, Float),
    normal : (Int32, Int32, Int32),
    layer_f : Float,
    uv_rect : (Float, Float, Float, Float),
    flip_v : Bool,
    shade : Float,
  ) => {
    emit_reversed_face(
      arrays,
      a,
      b,
      c,
      d,
      normal,
      uv_rect,
      flip_v,
      layer_f,
      tint,
      model_lighting(shade, chunk.light(x, y, z)),
    )
  }
  if (model.emit_mesh)(render_info, bx, by, bz, emit_face, emit_face_rev) {
    return
  }
  let is_double_sided = (model.double_sided)(render_info)
  for face in @shape.faces {
    guard face_lighting(chunk, model, render_info, face, render_block, x, y, z)
      is Some(lighting) else {
      continue
    }
    let custom_box = (model.face_box)(render_info, face.name)
    let (a, b, c, d) = face.corners_at(x, y, z, custom_box~)
    let rotate_uv = (model.rotate_uv)(render_info, face)
    let uv_rect = (model.uv_rect)(render_info, face.name)
    let layer_f = Float::from_int((model.face_layer)(render_info, face.name))
    let flip_v = flip_uv_for(face.name)
    emit_forward_face(
      arrays,
      rotate_uv,
      a,
      b,
      c,
      d,
      face.normal,
      uv_rect,
      flip_v,
      layer_f,
      tint,
      lighting,
    )
    if is_double_sided {
      emit_reversed_face(
        arrays,
        a,
        b,
        c,
        d,
        face.normal,
        uv_rect,
        flip_v,
        layer_f,
        tint,
        lighting,
      )
    }
  }
}

///|
/// Push the per-vertex colors of one block's faces into `target`.
fn emit_face_colors(
  chunk : PaddedChunk,
  target : Array[Float],
  render_block : @block.RenderBlock,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Unit {
  let model = render_block.block.model
  let render_info = chunk.face_source(render_block, x, y, z)
  let tint = render_block.block.tint
  let push_color = (count : Int32, shade : Float) => {
    model_lighting(shade, chunk.light(x, y, z)).push_colors(target, count, tint)
  }
  if (model.emit_colors)(render_info, push_color) {
    return
  }
  let is_double_sided = (model.double_sided)(render_info)
  for face in @shape.faces {
    guard face_lighting(chunk, model, render_info, face, render_block, x, y, z)
      is Some(lighting) else {
      continue
    }
    let count = if is_double_sided { 12 } else { 6 }
    lighting.push_colors(target, count, tint)
  }
}
