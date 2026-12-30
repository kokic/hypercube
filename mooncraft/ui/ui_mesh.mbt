///|
fn center_item_mesh(
  mesh : @mesh.MeshData,
  cx : Float,
  cy : Float,
  cz : Float,
  scale : Float,
) -> @mesh.MeshData {
  let positions : Array[Float] = []
  for i in 0..<mesh.count {
    positions.push((mesh.positions[i * 3] - cx) * scale)
    positions.push((mesh.positions[i * 3 + 1] - cy) * scale)
    positions.push((mesh.positions[i * 3 + 2] - cz) * scale)
  }
  { ..mesh, positions, }
}

///|
pub fn build_ui_item_mesh(
  registry : @block.RenderRegistry,
  internal_id : UInt32,
) -> @mesh.MeshData {
  let definition = @block.lookup_by_internal_id(internal_id)
  guard definition is Some(block) && block.door_pair() is Some(door) else {
    if definition is Some({ shape: Pane, .. }) {
      // Two end sections form a closed sheet with both thin edges exposed.
      let data = Array::make(8, @schema.AIR_ID)
      data[0] = internal_id
      data[1] = internal_id
      let mesh = @mesh.build_chunk_mesh(registry, data, b"", 2)
      return center_item_mesh(mesh, 1, 0.5F, 0.5F, 1)
    }
    let data = if definition is Some({ shape: Fence, .. }) {
      // A one-cell chunk with padded neighbours along X connects both rails
      // while meshing only the centre post.
      let padded = Array::make(27, @schema.AIR_ID)
      for x in 0..<3 {
        padded[12 + x] = internal_id
      }
      padded
    } else {
      [internal_id]
    }
    let mesh = @mesh.build_chunk_mesh(registry, data, b"", 1)
    if definition is Some({ shape: Trapdoor(_), .. }) {
      return center_panel_mesh(mesh, 1)
    }
    if definition is Some({ shape: Lantern, .. }) {
      // Centre the housing rather than the handle on the hand and slot pivot.
      return center_item_mesh(mesh, 0.5F, 5.0F / 16, 0.5F, 1.25F)
    }
    // A thin board leaves room to enlarge its pixel inlay in the slot.
    let scale = if definition is Some({ shape: Waymark(_), .. }) { 1.2F } else { 1.0F }
    return center_item_mesh(mesh, 0.5F, 0.5F, 0.5F, scale)
  }
  // One column in a 2³ chunk.
  let data = Array::make(8, @schema.AIR_ID)
  data[0] = door.lower
  data[4] = door.upper
  let mesh = @mesh.build_chunk_mesh(registry, data, b"", 2)
  center_panel_mesh(mesh, 0.625F)
}

///|
/// The grip follows the leaf, not the cell centre, in both the +X inventory
/// view and the -Z held view.
fn center_panel_mesh(mesh : @mesh.MeshData, scale : Float) -> @mesh.MeshData {
  fn middle(axis : Int32) -> Float {
    for i = 0, lo = 1.0F, hi = 0.0F; i < mesh.count; {
      let v = mesh.positions[i * 3 + axis]
      continue i + 1, lo.min(v), hi.max(v)
    } nobreak {
      (lo + hi) / 2
    }
  }
  center_item_mesh(mesh, middle(0), middle(1), middle(2), scale)
}
