///|
fn GameRuntime::emit_rabbit_dust(
  self : GameRuntime,
  model : @ffi.Float32Array,
  nodes : Array[@ffi.Float32Array],
) -> Unit {
  let m = model.values()
  let y = m[13]
  // A hop can finish while the navigation path is still climbing a step.
  guard m[5] > 0.0 && y == y.floor() else { return }
  let width = (m[0] * m[0] + m[2] * m[2]).sqrt()
  let depth = (m[8] * m[8] + m[10] * m[10]).sqrt()
  guard width > 0.0 && depth > 0.0 else { return }
  let strength = ((width + depth) * 0.5).sqrt().min(2.0)
  let count = (2.0 * strength).round().to_int().max(1)
  let chunks = self.chunk_runtime
  for (node, side) in [(0, -1.0), (2, 1.0)] {
    // Outer rear sole, in each foot mesh's coordinates, not its pivot's.
    let point = [side * 0.25, 0.0, 0.3125]
    ignore(@camera.transform_point(point, nodes[node], point))
    ignore(@camera.transform_point(point, model, point))
    guard (point[1] - y).abs() < 0.001 * m[5] else { continue }
    let x = point[0]
    let z = point[2]
    let wx = x.floor().to_int()
    let wz = z.floor().to_int()
    let wy = y.to_int()
    guard @level.get_block_id(chunks.chunk_map, chunks.chunk_size, wx, wy, wz) ==
      Some(@schema.AIR_ID) &&
      @level.get_block_id(chunks.chunk_map, chunks.chunk_size, wx, wy - 1, wz)
      is Some(id) &&
      @block.lookup_by_internal_id(id) is Some(block) else {
      continue
    }
    let u = x - wx.to_double()
    let v = z - wz.to_double()
    guard @level.bounds_at(block, chunks.chunk_map, chunks.chunk_size, wx, wy - 1, wz)
      .collision_boxes()
      .any(box => {
        box.max[1] == 1.0F &&
        box.min[0].to_double() <= u &&
        u <= box.max[0].to_double() &&
        box.min[2].to_double() <= v &&
        v <= box.max[2].to_double()
      }) &&
      self.ground_chip_emitter(block, x, y, z) is Some(chip) else {
      continue
    }
    for _ in 0..<count {
      let out = side * (0.4 + 0.6 * debris_random.double()) * strength / width
      let back = (0.15 + 0.7 * debris_random.double()) * strength / depth
      chip(
        m[0] * out + m[8] * back,
        0.8 + 0.6 * strength * debris_random.double(),
        m[2] * out + m[10] * back,
        (0.023 + 0.019 * debris_random.double()) * strength,
      )
    }
  }
}
