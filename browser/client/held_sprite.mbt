///|
fn build_held_sprite(
  rgba : @ffi.Uint8Array,
  first : Int32,
  stride : Int32,
  width : Int32,
  height : Int32,
  layer : Int32,
) -> @mesh.MeshData {
  let positions : Array[Float] = []
  let uvs : Array[Float] = []
  let colors : Array[Float] = []
  let w = Float::from_int(width)
  let h = Float::from_int(height)
  let z = 0.5F / w
  fn visible(x : Int32, y : Int32) -> Bool {
    x >= 0 && x < width && y >= 0 && y < height &&
    rgba.get((first + y * stride + x) * 4 + 3) > 0
  }

  // Use image coordinates for both caps. Each wall samples the center of
  // its solid texel, never the transparent texel across the edge.
  fn quad(
    a : (Float, Float, Float),
    b : (Float, Float, Float),
    c : (Float, Float, Float),
    d : (Float, Float, Float),
    normal : (Int32, Int32, Int32),
    texel : (Float, Float)?,
  ) -> Unit {
    let (nx, ny, nz) = normal
    let shade = @util.face_shade_scale(nx, ny, nz)
    let color : Array[Float] = [
      shade, shade, shade, 1, @util.light_level_scale(15), @util.light_level_scale(0),
    ]
    for vertex in [a, b, c, a, c, d] {
      let (x, y, depth) = vertex
      let (u, v) = texel.unwrap_or((x, y))
      positions.push(x - 0.5F)
      positions.push(0.5F - y)
      positions.push(depth)
      uvs.push(u)
      uvs.push(v)
      colors.append(color)
    }
  }

  quad((0, 0, z), (0, 1, z), (1, 1, z), (1, 0, z), (0, 0, 1), None)
  quad((0, 0, -z), (1, 0, -z), (1, 1, -z), (0, 1, -z), (0, 0, -1), None)
  for y in 0..<height {
    let top = Float::from_int(y) / h
    let bottom = Float::from_int(y + 1) / h
    for x in 0..<width {
      if !visible(x, y) {
        continue
      }
      let left = Float::from_int(x) / w
      let right = Float::from_int(x + 1) / w
      let center = ((left + right) * 0.5F, (top + bottom) * 0.5F)
      fn wall(
        x0 : Float,
        y0 : Float,
        x1 : Float,
        y1 : Float,
        nx : Int32,
        ny : Int32,
      ) -> Unit {
        quad(
          (x0, y0, z),
          (x1, y1, z),
          (x1, y1, -z),
          (x0, y0, -z),
          (nx, ny, 0),
          Some(center),
        )
      }

      if !visible(x, y - 1) {
        wall(left, top, right, top, 0, 1)
      }
      if !visible(x + 1, y) {
        wall(right, top, right, bottom, 1, 0)
      }
      if !visible(x, y + 1) {
        wall(right, bottom, left, bottom, 0, -1)
      }
      if !visible(x - 1, y) {
        wall(left, bottom, left, top, -1, 0)
      }
    }
  }
  let count = positions.length() / 3
  @mesh.MeshData::{
    positions,
    uvs,
    layers: Array::make(count, Float::from_int(layer)),
    colors,
    normals: [],
    count,
  }
}
