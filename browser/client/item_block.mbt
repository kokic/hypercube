///|
priv struct ItemMeshBuilder {
  positions : Array[Float]
  uvs : Array[Float]
  layers : Array[Float]
  colors : Array[Float]
  normals : Array[Float]
}

///|
fn ItemMeshBuilder::new() -> ItemMeshBuilder {
  { positions: [], uvs: [], layers: [], colors: [], normals: [] }
}

///|
/// Both block faces and sprite contours use clockwise winding. Coordinates
/// are in the original unit cell so partial shapes keep their model pivot.
fn ItemMeshBuilder::quad(
  self : ItemMeshBuilder,
  a : @shape.Vertex,
  b : @shape.Vertex,
  c : @shape.Vertex,
  d : @shape.Vertex,
  face : @shape.FaceName,
  layer : Int32,
  uv : (@shape.Vertex) -> (Float, Float),
  tint~ : @util.Rgba = (1.0F, 1.0F, 1.0F, 1.0F),
) -> Unit {
  let (nx, ny, nz) = face.normal()
  let shade = @util.face_shade_scale(nx, ny, nz)
  let (r, g, b_tint, alpha) = tint
  let color = [
    r * shade, g * shade, b_tint * shade, alpha,
    Float::from_int(@util.pack_light(15, 0).to_int()), 0.0F,
  ]
  for vertex in [a, b, c, a, c, d] {
    let (x, y, z) = vertex
    let (u, v) = uv(vertex)
    self.positions.push(x - 0.5F)
    self.positions.push(y - 0.5F)
    self.positions.push(z - 0.5F)
    self.uvs.push(u)
    self.uvs.push(v)
    self.layers.push(Float::from_int(layer))
    self.normals.push(Float::from_int(nx))
    self.normals.push(Float::from_int(ny))
    self.normals.push(Float::from_int(nz))
    self.colors.append(color)
  }
}

///|
fn ItemMeshBuilder::finish(self : ItemMeshBuilder) -> @mesh.MeshData {
  {
    positions: self.positions,
    uvs: self.uvs,
    layers: self.layers,
    colors: self.colors,
    normals: self.normals,
    count: self.layers.length(),
  }
}

///|
fn build_item_block(
  definition : @block.Block,
  block : @block.RenderBlock,
) -> @mesh.MeshData {
  // Inventory models use a north-facing front and an upward piston head;
  // the placement registry's default front is +X for both families.
  let state = match definition.facing {
    Horizontal => 3U // -Z
    Six => @genus.SixFacing::state_from_face(PosY)
    _ => definition.state
  }
  if definition.is_connected() ||
    definition.shape is (FenceGate(_) | Trapdoor(_) | Door(_) | CampCot | Waymark(_) | Lantern | Stairs(_)) {
    // Use the centred multi-part model shared by the hotbar and inventory.
    return @ui.build_ui_item_mesh(
      @block.render_registry,
      definition.internal_id(state~),
    )
  }
  let source = @shape.FaceSource::{ faces: block.faces, state, above: None, below: None }
  let model = block.block.model
  let mesh = ItemMeshBuilder::new()
  for face in @shape.faces {
    // Cactus caps cover the full texture, including the transparent rim.
    let custom_box = match (definition.shape, face.name) {
      (Cactus, PosY | NegY) => None
      _ => (model.face_box)(source, face.name)
    }
    let (a, b, c, d) = face.corners_at(0, 0, 0, custom_box~)
    let layer = (model.face_layer)(source, face.name)
    // Project in model space, not in chunk vertex order. A shortened face
    // (path, slab) samples just its occupied strip rather than stretching.
    fn uv(vertex : @shape.Vertex) -> (Float, Float) {
      let (x, y, z) = vertex
      match face.name {
        PosX => (1.0F - z, 1.0F - y)
        NegX => (z, 1.0F - y)
        PosY => (x, z)
        NegY => (x, 1.0F - z)
        PosZ => (x, 1.0F - y)
        NegZ => (1.0F - x, 1.0F - y)
      }
    }

    mesh.quad(a, b, c, d, face.name, layer, uv, tint=block.block.tint)
  }
  mesh.finish()
}
