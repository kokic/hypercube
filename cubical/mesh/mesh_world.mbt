///|
pub fn build_world_mesh(
  registry : @block.RenderRegistry,
  entries : Array[ChunkEntry],
  size : Int32,
) -> MeshData {
  let out = MeshDataBuffer::new()
  for entry in entries {
    let mesh = build_chunk_mesh(registry, entry.data, entry.light, size)
    let offset_x = Float::from_int(entry.x * size)
    let offset_y = Float::from_int(entry.y * size)
    let offset_z = Float::from_int(entry.z * size)
    out.append_with_offset(mesh, offset_x, offset_y, offset_z)
  }
  out.to_mesh_data()
}

///|
fn MeshSplit::place(
  self : MeshSplit,
  entry : ChunkEntry,
  size : Int32,
) -> MeshSplit {
  let offset_x = Float::from_int(entry.x * size)
  let offset_y = Float::from_int(entry.y * size)
  let offset_z = Float::from_int(entry.z * size)
  for part in [self.normal, self.leaf, self.water, self.translucent] {
    for i in 0..<part.count {
      let index = i * 3
      part.positions[index] = part.positions[index] + offset_x
      part.positions[index + 1] = part.positions[index + 1] + offset_y
      part.positions[index + 2] = part.positions[index + 2] + offset_z
    }
  }
  self
}

///|
/// Repeat the section's local vertex arithmetic before translation so the
/// selected faces match the depth written by the original section exactly.
pub fn build_world_block_mesh(
  registry : @block.RenderRegistry,
  entry : ChunkEntry,
  size : Int32,
  pos : @schema.BlockPos,
) -> MeshSplit {
  let targets = RenderBuckets::new(MeshFaceArrays::new)
  if PaddedChunk::new(registry, entry.data, entry.light, size) is Some(chunk) {
    emit_split_block_mesh(
      chunk,
      targets,
      pos.x - entry.x * size,
      pos.y - entry.y * size,
      pos.z - entry.z * size,
    )
  }
  targets.into_mesh_split().place(entry, size)
}

///|
pub fn build_world_mesh_split(
  registry : @block.RenderRegistry,
  entries : Array[ChunkEntry],
  size : Int32,
) -> MeshSplit {
  if entries.length() == 1 {
    let entry = entries[0]
    return build_chunk_mesh_split(registry, entry.data, entry.light, size).place(
      entry, size,
    )
  }
  let normal = MeshDataBuffer::new()
  let leaf = MeshDataBuffer::new()
  let water = MeshDataBuffer::new()
  let translucent = MeshDataBuffer::new()
  for entry in entries {
    let mesh = build_chunk_mesh_split(registry, entry.data, entry.light, size)
    let offset_x = Float::from_int(entry.x * size)
    let offset_y = Float::from_int(entry.y * size)
    let offset_z = Float::from_int(entry.z * size)
    normal.append_with_offset(mesh.normal, offset_x, offset_y, offset_z)
    leaf.append_with_offset(mesh.leaf, offset_x, offset_y, offset_z)
    water.append_with_offset(mesh.water, offset_x, offset_y, offset_z)
    translucent.append_with_offset(
      mesh.translucent,
      offset_x,
      offset_y,
      offset_z,
    )
  }
  MeshSplit::{
    normal: normal.to_mesh_data(),
    leaf: leaf.to_mesh_data(),
    water: water.to_mesh_data(),
    translucent: translucent.to_mesh_data(),
  }
}
