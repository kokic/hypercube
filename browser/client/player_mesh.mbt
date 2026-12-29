///|
priv struct PlayerMesh {
  head : @gltf.GltfPrimitiveInstance
  torso : @gltf.GltfPrimitiveInstance
  left_arm : @gltf.GltfPrimitiveInstance
  right_arm : @gltf.GltfPrimitiveInstance
  left_leg : @gltf.GltfPrimitiveInstance
  right_leg : @gltf.GltfPrimitiveInstance
}

///|
fn PlayerMesh::new(renderer : @gltf.GltfRenderer) -> PlayerMesh {
  let skin_size = 64.0
  fn part(
    shape : (Double, Double, Double, Double),
    skin : (Double, Double),
    outer : (Double, Double),
    expansion : Double,
  ) -> @gltf.GltfPrimitiveInstance {
    let (width, depth, bottom, top) = shape
    let layers = [(skin, 0.0), (outer, expansion)]
    let face_count = layers.length() * 6
    let positions = @ffi.Float32Array::new(face_count * 4 * 3)
    let normals = @ffi.Float32Array::new(face_count * 4 * 3)
    let texcoords = @ffi.Float32Array::new(face_count * 4 * 2)
    let indices = @ffi.Float32Array::new(face_count * 6)
    let p = positions.values()
    let n = normals.values()
    let uv = texcoords.values()
    let idx = indices.values()
    for layer, spec in layers {
      let ((u0, v0), pad) = spec
      let x = width * 0.5 + pad
      let z = depth * 0.5 + pad
      let hi = top + pad
      let lo = bottom - pad
      let corners = [
        (-x, hi, -z),
        (-x, hi, z),
        (x, hi, z),
        (x, hi, -z),
        (-x, lo, -z),
        (-x, lo, z),
        (x, lo, z),
        (x, lo, -z),
      ]
      // Both layers use the unexpanded dimensions of the skin's unfolded box.
      let u1 = u0 + depth
      let u2 = u1 + width
      let u3 = u2 + depth
      let v1 = v0 + depth
      let v2 = v1 + (top - bottom)
      // Outside CCW from the upper left. Both caps put the front edge at v1.
      let faces = [
        ([0, 4, 5, 1], (-1.0, 0.0, 0.0), u0, v1, u1, v2),
        ([1, 5, 6, 2], (0.0, 0.0, 1.0), u1, v1, u2, v2),
        ([2, 6, 7, 3], (1.0, 0.0, 0.0), u2, v1, u3, v2),
        ([3, 7, 4, 0], (0.0, 0.0, -1.0), u3, v1, u3 + width, v2),
        ([0, 1, 2, 3], (0.0, 1.0, 0.0), u1, v0, u2, v1),
        ([5, 4, 7, 6], (0.0, -1.0, 0.0), u2, v1, u2 + width, v0),
      ]
      for side, face in faces {
        let (quad, (nx, ny, nz), left, upper, right, lower) = face
        let face_index = layer * faces.length() + side
        let first = face_index * 4
        for i, corner in quad {
          let (px, py, pz) = corners[corner]
          let vertex = first + i
          p[vertex * 3] = px
          p[vertex * 3 + 1] = py
          p[vertex * 3 + 2] = pz
          n[vertex * 3] = nx
          n[vertex * 3 + 1] = ny
          n[vertex * 3 + 2] = nz
          let u = if i < 2 { left } else { right }
          let v = if i == 0 || i == 3 { upper } else { lower }
          uv[vertex * 2] = u / skin_size
          uv[vertex * 2 + 1] = v / skin_size
        }
        for i, offset in [0, 1, 2, 0, 2, 3] {
          idx[face_index * 6 + i] = (first + offset).to_double()
        }
      }
    }
    @gltf.build_gltf_primitive(
      renderer.gpu,
      positions,
      normals,
      texcoords,
      indices,
      0,
    )
  }

  let arm = (4.0, 4.0, -10.0, 2.0)
  let leg = (4.0, 4.0, -12.0, 0.0)
  {
    head: part((8.0, 8.0, -4.0, 4.0), (0.0, 0.0), (32.0, 0.0), 0.5),
    torso: part((8.0, 4.0, 0.0, 12.0), (16.0, 16.0), (16.0, 32.0), 0.25),
    left_arm: part(arm, (32.0, 48.0), (48.0, 48.0), 0.25),
    right_arm: part(arm, (40.0, 16.0), (40.0, 32.0), 0.25),
    left_leg: part(leg, (16.0, 48.0), (0.0, 48.0), 0.25),
    right_leg: part(leg, (0.0, 16.0), (0.0, 32.0), 0.25),
  }
}
