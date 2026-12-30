///|
pub type Neighbor = (@shape.FaceName) -> @schema.InternalID

///|
/// Geometry source, independent of the game's block families.
pub(all) enum Geometry {
  Empty
  Procedural
  Connected((Neighbor) -> UInt32)
  Gltf
}

///|
/// Render channels consumed by the world renderer.
pub(all) enum RenderPass {
  Opaque
  Tinted
  Liquid
  Translucent
}

///|
/// Engine-facing block description. Games supply models and resolved material
/// properties without exposing item categories or gameplay behavior.
pub(all) struct Block {
  name : @schema.UniqueID
  state : UInt32
  occlusion_cull : Bool
  inter_cull : Bool
  luminance : Int32
  opacity : Int32
  geometry : Geometry
  model : @shape.Model
  tint : @util.Rgba
  render_pass : RenderPass
  selectable : Bool
  collision_boxes : (UInt32) -> Array[@shape.Box]
  raycast_boxes : (UInt32) -> Array[@shape.Box]
  outline_boxes : (UInt32) -> Array[@shape.Box]
}

///|
pub(all) struct RenderBlock {
  block : Block
  faces : @shape.FaceLayerIndices
  neighbor_faces : ((Neighbor) -> @shape.FaceLayerIndices)?
  internal_id : @schema.InternalID
}
