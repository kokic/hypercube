///|
const LADDER_CLIMB_SPEED : Double = 3.0

///|
const LADDER_SLIDE_SPEED : Double = 1.5

///|
priv enum LadderContact {
  Rungs(@shape.FaceName, top~ : Double)
  Lip(@shape.FaceName)
}

///|
fn LadderContact::outward(
  self : LadderContact,
  dx : Double,
  dz : Double,
) -> Double {
  let face = match self {
    Rungs(face, ..) | Lip(face) => face
  }
  let (nx, _, nz) = face.normal()
  let along = dx * nx.to_double() + dz * nz.to_double()
  // The projection of a sideways key at a cardinal yaw can be nonzero.
  if along.abs() < (dx.abs() + dz.abs()) * 1.0e-8 { 0.0 } else { along }
}

///|
fn PlayerCollider::ladder_contact(
  self : PlayerCollider,
  pos : Array[Double],
  feet~ : Double = pos[1],
) -> LadderContact? {
  let (x0, x1) = self.span(pos, 0)
  let (_, head) = self.span(pos, 1)
  let (z0, z1) = self.span(pos, 2)
  // Descending order also finds the first rung crossed during a fall.
  // Include the thin ledge underfoot, but prefer a rung beside the body.
  let bottom = feet.ceil().to_int() - 1
  for wy = head.ceil().to_int() - 1; wy >= bottom; wy = wy - 1 {
    for wx in x0.floor().to_int()..<x1.ceil().to_int() {
      for wz in z0.floor().to_int()..<z1.ceil().to_int() {
        guard @level.get_block_id(self.chunk_map, self.size, wx, wy, wz)
          .bind(@block.lookup_by_internal_id) is Some(block) else { continue }
        let direction = match block.shape {
          Ladder(direction) => direction
          Trapdoor(panel) if panel.is_open => {
            guard @level.get_block_id(self.chunk_map, self.size, wx, wy - 1, wz)
              .bind(@block.lookup_by_internal_id) is Some({ shape: Ladder(below), .. }) &&
              below.state() == panel.direction.state() else { continue }
            below
          }
          _ => continue
        }
        let face = direction.face()
        let bounds = @level.bounds_at(block, self.chunk_map, self.size, wx, wy, wz)
        let box = bounds.collision_boxes()[0]
        let left = wx.to_double() + box.min[0].to_double()
        let right = wx.to_double() + box.max[0].to_double()
        let near = wz.to_double() + box.min[2].to_double()
        let far = wz.to_double() + box.max[2].to_double()
        // A ladder spans its whole cell tangentially. Only its exposed face
        // is climbable; touching the edge or the supporting wall isn't enough.
        let gap = match direction {
          PosX => x0 - right
          NegX => left - x1
          PosZ => z0 - far
          NegZ => near - z1
        }
        let top = wy.to_double() + box.max[1].to_double()
        if feet < top && gap >= 0.0 && gap <= self.entity_radius {
          return Some(Rungs(face, top~))
        }
        if feet == top && x0 < right && x1 > left && z0 < far && z1 > near {
          return Some(Lip(face))
        }
      }
    }
  }
  None
}
