///|
/// Merge baked glTF geometry (route A) into the same chunk mesh buffers that
/// procedural block faces use. Positions are model-space [0,1] and get the
/// block offset added. Each triangle carries the light of its host voxel.
fn emit_gltf_block_into(
  model : @gltf.GltfBakedModel,
  ox : Float,
  oy : Float,
  oz : Float,
  layer_f : Float,
  light : LightSample,
  positions : Array[Float],
  uvs : Array[Float],
  layers : Array[Float],
  colors : Array[Float],
) -> Unit {
  for primitive in model.primitives {
    let primitive_positions = primitive.positions
    let primitive_uvs = primitive.uvs
    for i in 0..<(primitive_positions.length() / 3) {
      let base = i * 3
      positions.push(primitive_positions[base] + ox)
      positions.push(primitive_positions[base + 1] + oy)
      positions.push(primitive_positions[base + 2] + oz)
      uvs.push(primitive_uvs[i * 2])
      uvs.push(primitive_uvs[i * 2 + 1])
      layers.push(layer_f)
    }
  }
  emit_gltf_colors_into(model, light, colors)
}

///|
/// Recompute only per-vertex colors for baked glTF geometry, in the same
/// vertex order as `emit_gltf_block_into`.
fn emit_gltf_colors_into(
  model : @gltf.GltfBakedModel,
  light : LightSample,
  colors : Array[Float],
) -> Unit {
  for primitive in model.primitives {
    let tint = (
      primitive.factor_r,
      primitive.factor_g,
      primitive.factor_b,
      primitive.factor_a,
    )
    for shade in primitive.shades {
      model_lighting(shade, light).push_colors(colors, 3, tint)
    }
  }
}
