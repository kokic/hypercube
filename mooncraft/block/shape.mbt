///|
#warnings("-unused_constructor")
pub enum Shape {
  Air
  Cube
  GrassPath
  Slab
  VerticalSlab
  Stairs(@genus.Stair)
  Fence
  Pane
  FenceGate(@genus.HingedPanel)
  Trapdoor(@genus.HingedPanel)
  Door(@genus.Door)
  CampCot
  Waymark(@genus.Waymark)
  Lantern
  Ladder(@genus.HorizontalFacing)
  Liquid
  Cactus
  Torch
  RedstoneTorch
  RedstoneTorchClassic
  /// Render shape whose geometry comes from a baked glTF model.
  Gltf
  Plant(Plant)
}

///|
pub(all) enum TreeSpecies {
  Oak
  Birch
  Spruce
  Acacia
  Jungle
  DarkOak
}

///|
pub enum Plant {
  Sapling(TreeSpecies)
  BerryShoot
  BerryBush
  RipeBerryBush
  WheatShoot
  WheatSprout
  WheatHead
  RipeWheat
}

///|
pub(all) enum RaycastMode {
  Skip
  Bounds
  LiquidBounds
}

///|
pub(all) struct BlockProfile {
  model : @shape.Model
  collision_boxes : (UInt32) -> Array[@shape.Box]
  raycast_boxes : (UInt32) -> Array[@shape.Box]
  outline_boxes : (UInt32) -> Array[@shape.Box]
  selectable : Bool
  raycast_mode : RaycastMode
}

///|
fn Block::profile(block : Block) -> BlockProfile {
  profile_by_block(block)
}

///|
pub fn is_camp_cot(id : @schema.InternalID) -> Bool {
  lookup_by_internal_id(id) is Some({ shape: CampCot, .. })
}

///|
pub fn model_by_block(block : Block) -> @shape.Model {
  block.profile().model
}

///|
pub fn Block::is_selectable(block : Block) -> Bool {
  block.profile().selectable
}

///|
/// A resolved model state is local to the query. In particular it must never
/// be encoded as the variant of an item, a voxel or a saved block.
struct Bounds {
  profile : BlockProfile
  state : UInt32
}

///|
pub fn Block::bounds(
  self : Block,
  neighbor : (@shape.FaceName) -> @schema.InternalID,
) -> Bounds {
  let state = match self.geometry() {
    Connected(resolve) => resolve(neighbor)
    _ => self.state
  }
  { profile: self.profile(), state, }
}

///|
pub fn Bounds::collision_boxes(self : Bounds) -> Array[@shape.Box] {
  (self.profile.collision_boxes)(self.state)
}

///|
pub fn Bounds::outline_boxes(self : Bounds) -> Array[@shape.Box] {
  (self.profile.outline_boxes)(self.state)
}
