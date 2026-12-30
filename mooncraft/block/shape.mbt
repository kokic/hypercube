///|
#warnings("-unused_constructor")
pub enum Shape {
  Air
  Cube
  GrassPath
  Slab
  VerticalSlab
  Stairs
  FenceGate(@genus.FenceGate)
  Door(@genus.Door)
  CampCot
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
pub enum Plant {
  OakSapling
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
pub fn Block::collision_boxes(block : Block) -> Array[@shape.Box] {
  (block.profile().collision_boxes)(block.state)
}

///|
pub fn Block::is_selectable(block : Block) -> Bool {
  block.profile().selectable
}

///|
pub fn Block::outline_boxes(block : Block) -> Array[@shape.Box] {
  (block.profile().outline_boxes)(block.state)
}

///|
pub fn get_shape_desc(internal_id : @schema.InternalID) -> @shape.Source? {
  lookup_by_internal_id(internal_id).map(block => @shape.Source::{
    boxes: block.collision_boxes(),
    facing: -1,
  })
}

///|
pub fn get_outline_desc(internal_id : @schema.InternalID) -> @shape.Source? {
  lookup_by_internal_id(internal_id).map(block => @shape.Source::{
    boxes: block.outline_boxes(),
    facing: -1,
  })
}
