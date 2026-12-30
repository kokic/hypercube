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
fn Block::is_farmland(self : Block) -> Bool {
  self.name == "farmland"
}

///|
pub fn is_farmland(id : @schema.InternalID) -> Bool {
  lookup_by_internal_id(id).map_or(false, Block::is_farmland)
}

///|
/// Water must touch an edge of the soil itself, not the crop above it.
pub fn has_irrigation(neighbor : @engine.Neighbor) -> Bool {
  @genus.horizontal_directions.any(dir => {
    lookup_by_internal_id(neighbor(dir.face())).map_or(false, Block::is_water)
  })
}

///|
/// An attachment depends on one adjacent support. The upper half
/// of a door is paired with the lower half, not independently supported.
pub enum Attachment {
  Wheat
  Door
  StandingWaymark
  StandingLantern
  HangingLantern
  MountedTorch(@genus.TorchMount)
  WallMount(@genus.HorizontalFacing)
}

///|
pub fn Block::attachment(self : Block) -> Attachment? {
  match self.shape {
    Plant(WheatShoot | WheatSprout | WheatHead | RipeWheat) => Some(Wheat)
    Door(panel) if !panel.is_upper => Some(Door)
    Waymark(_) => Some(StandingWaymark)
    Lantern => Some(if self.state == 1 { HangingLantern } else { StandingLantern })
    shape if shape.is_torch() =>
      Some(MountedTorch(@genus.torch_mounts[self.state.reinterpret_as_int()]))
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
    Wheat | Door | StandingWaymark | StandingLantern => PosY
    HangingLantern => NegY
    MountedTorch(mount) => mount.face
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
    MountedTorch(mount) => {
      guard lookup_by_internal_id(id) is Some(support) && !support.shape.is_torch() else {
        false
      }
      // A fence post covers the foot of a standing torch, not a full face.
      support.covers_face(mount.face, @genus.Torch::shape_box_by_state(mount.state))
    }
    _ => has_full_face(id, self.face())
  }
}

///|
fn Block::covers_face(
  self : Block,
  face : @shape.FaceName,
  footprint : @shape.Box,
) -> Bool {
  // Breaking a support only removes its direct attachments. These fixtures
  // must not carry another fixture even if a collision box reaches the edge.
  guard !(self.shape is (Ladder(_) | Trapdoor(_) | Waymark(_))) else { false }
  // Both tiers meet on the back of a stair. Neither box alone spans it.
  if self.shape is Stairs(stair) &&
    @genus.opposite_face_name(stair.direction.face()).index() == face.index() {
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
