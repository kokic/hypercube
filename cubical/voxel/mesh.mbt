///|
/// Replacement mesh for one chunk. Positions are world coordinates; triangles
/// use clockwise front faces, matching the geometry extracted from Mooncraft.
/// A zero count tells the renderer to release the chunk's previous GPU mesh.
pub struct ChunkMesh {
  x : Int32
  y : Int32
  z : Int32
  positions : Array[Float]
  colors : Array[Float]
  normals : Array[Float]
  count : Int32
}

///|
/// Sample the three voxels outside a face that meet at one of its corners.
/// Two occupied sides fully occlude the corner, even if the diagonal is empty.
fn corner_ambient(
  padded : Array[@util.Rgba?],
  stride : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
  normal : (Int32, Int32, Int32),
  corner : (Int32, Int32, Int32),
) -> Float {
  let (nx, ny, nz) = normal
  let (cx, cy, cz) = corner
  let ((ax, ay, az), (bx, by, bz)) = if nx != 0 {
    ((0, cy * 2 - 1, 0), (0, 0, cz * 2 - 1))
  } else if ny != 0 {
    ((cx * 2 - 1, 0, 0), (0, 0, cz * 2 - 1))
  } else {
    ((cx * 2 - 1, 0, 0), (0, cy * 2 - 1, 0))
  }
  let occupied = (dx, dy, dz) => {
    padded[((y + ny + dy + 1) * stride + z + nz + dz + 1) * stride +
    x +
    nx +
    dx +
    1]
    is Some(_)
  }
  let side_a = occupied(ax, ay, az)
  let side_b = occupied(bx, by, bz)
  let occlusion = if side_a && side_b {
    3
  } else {
    (if side_a { 1 } else { 0 }) +
    (if side_b { 1 } else { 0 }) +
    (if occupied(ax + bx, ay + by, az + bz) { 1 } else { 0 })
  }
  1.0F - Float::from_int(occlusion) * 0.18F
}

///|
fn World::build_chunk_mesh(
  self : World,
  cx : Int32,
  cy : Int32,
  cz : Int32,
) -> ChunkMesh {
  let positions : Array[Float] = []
  let colors : Array[Float] = []
  let normals : Array[Float] = []
  if self.chunks.get((cx, cy, cz)) is Some(chunk) {
    let padded = @storage.build_padded_region(
      CHUNK_SIZE,
      CHUNK_SIZE,
      (cx * CHUNK_SIZE, cy * CHUNK_SIZE, cz * CHUNK_SIZE),
      None,
      (x, y, z) => self.chunks.get((x, y, z)).map(chunk => chunk.cells),
    )
    let stride = CHUNK_SIZE + 2
    for y in 0..<CHUNK_SIZE {
      for z in 0..<CHUNK_SIZE {
        for x in 0..<CHUNK_SIZE {
          guard chunk.cells[(y * CHUNK_SIZE + z) * CHUNK_SIZE + x]
            is Some((r, g, b, _)) else {
            continue
          }
          let wx = cx * CHUNK_SIZE + x
          let wy = cy * CHUNK_SIZE + y
          let wz = cz * CHUNK_SIZE + z
          for face in @geometry.faces {
            let (nx, ny, nz) = face.normal
            guard padded[((y + ny + 1) * stride + z + nz + 1) * stride +
              x +
              nx +
              1]
              is None else {
              continue
            }
            let ambient = face.corners.map(corner => {
              corner_ambient(padded, stride, x, y, z, face.normal, corner)
            })
            // Join the darker pair to avoid a bright seam across the quad.
            let indices = if ambient[0] + ambient[2] > ambient[1] + ambient[3] {
              [0, 1, 3, 1, 2, 3]
            } else {
              [0, 1, 2, 0, 2, 3]
            }
            for index in indices {
              let (vx, vy, vz) = face.corners[index]
              positions.push(Float::from_int(wx + vx))
              positions.push(Float::from_int(wy + vy))
              positions.push(Float::from_int(wz + vz))
              colors.push(r * ambient[index])
              colors.push(g * ambient[index])
              colors.push(b * ambient[index])
              normals.push(Float::from_int(nx))
              normals.push(Float::from_int(ny))
              normals.push(Float::from_int(nz))
            }
          }
        }
      }
    }
  }
  {
    x: cx,
    y: cy,
    z: cz,
    positions,
    colors,
    normals,
    count: positions.length() / 3,
  }
}

///|
/// Build each dirty chunk once after a batch of edits, then consume the updates.
pub fn World::take_mesh_updates(self : World) -> Array[ChunkMesh] {
  let meshes = self.dirty
    .keys()
    .map(key => {
      let (x, y, z) = key
      self.build_chunk_mesh(x, y, z)
    })
    .to_array()
  self.dirty.clear()
  meshes
}
