///|
priv struct PlayerLeg {
  straight : @gltf.GltfPrimitiveInstance
  thigh : @gltf.GltfPrimitiveInstance
  shin : @gltf.GltfPrimitiveInstance
}

///|
priv enum SkinSection {
  Whole
  Thigh
  Shin
}

///|
priv struct PlayerMesh {
  head : @gltf.GltfPrimitiveInstance
  torso : @gltf.GltfPrimitiveInstance
  left_arm : @gltf.GltfPrimitiveInstance
  right_arm : @gltf.GltfPrimitiveInstance
  left_leg : PlayerLeg
  right_leg : PlayerLeg
}

///|
fn PlayerMesh::new(renderer : @gltf.GltfRenderer) -> PlayerMesh {
  let skin_size = 64.0
  fn part(
    shape : (Double, Double, Double, Double),
    skin : (Double, Double),
    outer : (Double, Double),
    expansion : Double,
    section : SkinSection,
  ) -> @gltf.GltfPrimitiveInstance {
    let (width, depth, bottom, top) = shape
    let layers = [(skin, 0.0), (outer, expansion)]
    let face_count = layers.length() * 6
    let positions = @ffi.Float32Array::new(face_count * 4 * 3)
    let normals = @ffi.Float32Array::new(face_count * 4 * 3)
    let texcoords = @ffi.Float32Array::new(face_count * 4 * 2)
    let indices = FixedArray::make(face_count * 6, 0U)
    let p = positions.values()
    let n = normals.values()
    let uv = texcoords.values()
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
      let v1 = v0 + depth + (if section is Shin { 6.0 } else { 0.0 })
      let v2 = v1 + (top - bottom)
      // At the bent knee, close each cut with its adjacent row of fabric
      // rather than repeating the sole or waistband from the skin.
      let (top_v, top_end) = if section is Shin {
        (v1, v1 + 1.0)
      } else {
        (v0, v1)
      }
      let (bottom_v, bottom_end) = if section is Thigh {
        (v2, v2 - 1.0)
      } else {
        (v0 + depth, v0)
      }
      // Outside CCW from the upper left.
      let faces = [
        ([0, 4, 5, 1], (-1.0, 0.0, 0.0), u0, v1, u1, v2),
        ([1, 5, 6, 2], (0.0, 0.0, 1.0), u1, v1, u2, v2),
        ([2, 6, 7, 3], (1.0, 0.0, 0.0), u2, v1, u3, v2),
        ([3, 7, 4, 0], (0.0, 0.0, -1.0), u3, v1, u3 + width, v2),
        ([0, 1, 2, 3], (0.0, 1.0, 0.0), u1, top_v, u2, top_end),
        ([5, 4, 7, 6], (0.0, -1.0, 0.0), u2, bottom_v, u2 + width, bottom_end),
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
          indices[face_index * 6 + i] = (first + offset).reinterpret_as_uint()
        }
      }
    }
    @gltf.build_gltf_primitive(
      renderer.gpu,
      positions,
      normals,
      texcoords,
      Some(indices),
      0,
    )
  }

  fn leg(skin : (Double, Double), outer : (Double, Double)) -> PlayerLeg {
    let half = (4.0, 4.0, -6.0, 0.0)
    {
      straight: part((4.0, 4.0, -12.0, 0.0), skin, outer, 0.25, Whole),
      thigh: part(half, skin, outer, 0.25, Thigh),
      shin: part(half, skin, outer, 0.25, Shin),
    }
  }

  let arm = (4.0, 4.0, -10.0, 2.0)
  {
    head: part((8.0, 8.0, -4.0, 4.0), (0.0, 0.0), (32.0, 0.0), 0.5, Whole),
    torso: part((8.0, 4.0, 0.0, 12.0), (16.0, 16.0), (16.0, 32.0), 0.25, Whole),
    left_arm: part(arm, (32.0, 48.0), (48.0, 48.0), 0.25, Whole),
    right_arm: part(arm, (40.0, 16.0), (40.0, 32.0), 0.25, Whole),
    left_leg: leg((16.0, 48.0), (0.0, 48.0)),
    right_leg: leg((0.0, 16.0), (0.0, 32.0)),
  }
}
