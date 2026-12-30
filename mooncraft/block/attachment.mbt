///|
fn Shape::is_torch(self : Shape) -> Bool {
  match self {
    Torch | RedstoneTorch | RedstoneTorchClassic => true
    _ => false
  }
}

///|
pub fn is_grass(name : @schema.UniqueID) -> Bool {
  name is ("grass" | "pre-classic.grass")
}

///|
pub fn is_plant_soil(id : @schema.InternalID) -> Bool {
  lookup_by_internal_id(id) is Some(soil) &&
  (is_grass(soil.name) || soil.name == "dirt")
}

///|
pub fn is_farmland(id : @schema.InternalID) -> Bool {
  lookup_by_internal_id(id) is Some({ name: "farmland", .. })
}

///|
/// An attachment depends on one adjacent support. The upper half
/// of a door is paired with the lower half, not independently supported.
pub enum Attachment {
  Wheat
  Door
  StandingLantern
  HangingLantern
  WallMount(@genus.HorizontalFacing)
}

///|
pub fn Block::attachment(self : Block) -> Attachment? {
  match self.shape {
    Plant(WheatShoot | WheatSprout | WheatHead | RipeWheat) => Some(Wheat)
    Door(panel) if !panel.is_upper => Some(Door)
    Lantern => Some(if self.state == 1 { HangingLantern } else { StandingLantern })
    Ladder(direction) | Trapdoor({ direction, .. }) => Some(WallMount(direction))
    _ => None
  }
}

///|
pub fn attachment(id : @schema.InternalID) -> Attachment? {
  lookup_by_internal_id(id).bind(Block::attachment)
}

///|
/// The normal points from the supporting block towards the attachment.
pub fn Attachment::face(self : Attachment) -> @shape.FaceName {
  match self {
    Wheat | Door | StandingLantern => PosY
    HangingLantern => NegY
    WallMount(direction) => direction.face()
  }
}

///|
pub fn Attachment::support(
  self : Attachment,
  pos : @schema.BlockPos,
) -> @schema.BlockPos {
  let (dx, dy, dz) = self.face().normal()
  @schema.BlockPos(pos.x - dx, pos.y - dy, pos.z - dz)
}

///|
let wall_footprint : @shape.Box = { min: [0, 0, 0], max: [1, 1, 1] }

///|
pub fn has_full_face(id : @schema.InternalID, face : @shape.FaceName) -> Bool {
  guard lookup_by_internal_id(id) is Some(block) else { false }
  block.covers_face(face, wall_footprint)
}

///|
pub fn Attachment::supported_by(
  self : Attachment,
  id : @schema.InternalID,
) -> Bool {
  match self {
    Wheat => is_farmland(id)
    _ => has_full_face(id, self.face())
  }
}

///|
fn torch_placement(
  support_id : @schema.InternalID,
  face : @shape.FaceName,
) -> UInt32? {
  guard !(face is NegY) && lookup_by_internal_id(support_id) is Some(support) &&
    !support.shape.is_torch() else { None }
  let state = @genus.Torch::state_from_face(face)
  guard support.covers_face(face, @genus.Torch::shape_box_by_state(state)) else { None }
  Some(state)
}

///|
fn Block::covers_face(
  self : Block,
  face : @shape.FaceName,
  footprint : @shape.Box,
) -> Bool {
  // Rungs and moving panels may carry the player, but not other fixtures.
  guard !(self.shape is (Ladder(_) | Trapdoor(_))) else { false }
  // Both tiers meet on the back of a stair. Neither box alone spans it.
  if self.shape is Stairs &&
    @genus.HorizontalFacing::source_face_for_world_face(face, self.state) is NegX {
    return true
  }
  let (x, y, z) = face.normal()
  let normal = [x, y, z]
  // Support must be intrinsic: a rail added by its own neighbor cannot
  // provide the supporting face for that neighbor.
  (self.profile().collision_boxes)(self.state).any(box => {
    for axis, direction in normal {
      let covers = match direction {
        1 => box.max[axis] == 1.0F
        -1 => box.min[axis] == 0.0F
        _ =>
          box.min[axis] <= footprint.min[axis] && box.max[axis] >= footprint.max[axis]
      }
      guard covers else { break false }
    } nobreak {
      true
    }
  })
}
