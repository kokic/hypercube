///|
fn build_held_sprite(
  rgba : @ffi.Uint8Array,
  first : Int32,
  stride : Int32,
  width : Int32,
  height : Int32,
  layer : Int32,
) -> @mesh.MeshData {
  let mesh = ItemMeshBuilder::new()
  let w = Float::from_int(width)
  let h = Float::from_int(height)
  // Generated items occupy z = 7.5..8.5 in the 16-unit model, regardless
  // of the resolution of the image that supplies their cutout silhouette.
  let front = 8.5F / 16.0F
  let back = 7.5F / 16.0F
  fn visible(x : Int32, y : Int32) -> Bool {
    x >= 0 && x < width && y >= 0 && y < height &&
    rgba.get((first + y * stride + x) * 4 + 3) > 0
  }

  fn cap(vertex : @shape.Vertex) -> (Float, Float) {
    let (x, y, _) = vertex
    (x, 1.0F - y)
  }

  mesh.quad(
    (0, 1, front), (1, 1, front), (1, 0, front), (0, 0, front), PosZ, layer, cap,
  )
  mesh.quad(
    (0, 1, back), (0, 0, back), (1, 0, back), (1, 1, back), NegZ, layer, cap,
  )
  for y in 0..<height {
    let top = 1.0F - Float::from_int(y) / h
    let bottom = 1.0F - Float::from_int(y + 1) / h
    for x in 0..<width {
      if !visible(x, y) {
        continue
      }
      let left = Float::from_int(x) / w
      let right = Float::from_int(x + 1) / w
      // Sample inside the opaque texel, never on a transparent boundary.
      let center = ((left + right) * 0.5F, 1.0F - (top + bottom) * 0.5F)
      fn wall(
        x0 : Float,
        y0 : Float,
        x1 : Float,
        y1 : Float,
        face : @shape.FaceName,
      ) -> Unit {
        mesh.quad(
          (x0, y0, front),
          (x0, y0, back),
          (x1, y1, back),
          (x1, y1, front),
          face,
          layer,
          _ => center,
        )
      }

      if !visible(x, y - 1) {
        wall(left, top, right, top, PosY)
      }
      if !visible(x + 1, y) {
        wall(right, top, right, bottom, PosX)
      }
      if !visible(x, y + 1) {
        wall(right, bottom, left, bottom, NegY)
      }
      if !visible(x - 1, y) {
        wall(left, bottom, left, top, NegX)
      }
    }
  }
  mesh.finish()
}
