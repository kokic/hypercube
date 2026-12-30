///|
let horizontal : Array[@genus.HorizontalFacing] = [PosX, NegX, PosZ, NegZ]

///|
/// A gate swings about its fixed posts, perpendicular to its facing. Walls
/// must present a complete side to the rail, not merely touch the cell edge.
fn Block::accepts_rail(self : Block, from_post : @shape.FaceName) -> Bool {
  match self.shape {
    Fence => true
    FenceGate(gate) => gate.direction.face().axis_index() != from_post.axis_index()
    Cube => !(self.material is TintedLeaf)
    Slab | VerticalSlab | Stairs =>
      self.covers_face(@genus.opposite_face_name(from_post), wall_footprint)
    _ => false
  }
}

///|
/// Index by the direction *from* a post. Include render-only definitions so
/// a lit furnace is the same wall in the padded mesh as in world queries.
let rail_ends : @hashmap.HashMap[@schema.InternalID, UInt32] = {
  let ends = @hashmap.HashMap([])
  for block in render_definitions() {
    ends[block.internal_id()] = horizontal.fold(init=0U, (mask, dir) => {
      if block.accepts_rail(dir.face()) { mask | dir.rail_bit() } else { mask }
    })
  }
  ends
}

///|
fn fence_state(neighbor : (@shape.FaceName) -> @schema.InternalID) -> UInt32 {
  horizontal.fold(init=0U, (mask, dir) => {
    let ends = rail_ends.get(neighbor(dir.face())).unwrap_or(0U)
    mask | (ends & dir.rail_bit())
  })
}
