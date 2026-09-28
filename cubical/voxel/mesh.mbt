///|
/// Replacement mesh for one chunk. Positions are world coordinates; triangles
/// use clockwise front faces, matching the geometry extracted from Mooncraft.
/// A zero count tells the renderer to release the chunk's previous GPU mesh.
pub struct ChunkMesh {
  x : Int
  y : Int
  z : Int
  positions : Array[Float]
  colors : Array[Float]
  normals : Array[Float]
  count : Int
}

///|
fn World::build_chunk_mesh(
  self : World,
  cx : Int,
  cy : Int,
  cz : Int,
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
            is Some(color) else {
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
            let (a, b, c, d) = face.corners_at(wx, wy, wz)
            for (vx, vy, vz) in [a, b, c, a, c, d] {
              positions.push(vx)
              positions.push(vy)
              positions.push(vz)
              colors.push(color.r)
              colors.push(color.g)
              colors.push(color.b)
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
