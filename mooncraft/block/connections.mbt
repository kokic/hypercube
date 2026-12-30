///|
pub fn Block::is_connected(self : Block) -> Bool {
  self.geometry() is Connected(_)
}

///|
fn Block::is_wall(self : Block, from_post : @shape.FaceName) -> Bool {
  match self.shape {
    Cube => !(self.material is TintedLeaf)
    Slab | VerticalSlab | Stairs(_) =>
      self.covers_face(@genus.opposite_face_name(from_post), wall_footprint)
    _ => false
  }
}

///|
type Connections = ((@shape.FaceName) -> @schema.InternalID) -> UInt32

///|
/// Cache which directions can terminate at each neighbor, including render-only
/// definitions so a lit furnace is the same wall in meshes and world queries.
fn connections(accepts : (Block, @shape.FaceName) -> Bool) -> Connections {
  let ends = @hashmap.HashMap([])
  let directions = @genus.horizontal_directions
  for block in render_definitions() {
    ends[block.internal_id()] = directions.fold(init=0U, (mask, dir) => {
      if accepts(block, dir.face()) { mask | dir.connection_bit() } else { mask }
    })
  }
  neighbor => directions.fold(init=0U, (mask, dir) => {
    let allowed = ends.get(neighbor(dir.face())).unwrap_or(0U)
    mask | (allowed & dir.connection_bit())
  })
}

///|
let fence_state : Connections = connections((block, face) => {
  match block.shape {
    Fence => true
    FenceGate(gate) => gate.direction.face().axis_index() != face.axis_index()
    _ => block.is_wall(face)
  }
})

///|
let pane_state : Connections = connections((block, face) => {
  block.shape is Pane || block.is_wall(face)
})
