///|
/// The horizontal front is the low end facing the player on placement.
fn stairs_parts(front : HorizontalFacing) -> Array[BoxPart] {
  let upper : @shape.Box = match front {
    PosX => { min: [0, SLAB_MAX_Y, 0], max: [0.5F, 1, 1] }
    NegX => { min: [0.5F, SLAB_MAX_Y, 0], max: [1, 1, 1] }
    PosZ => { min: [0, SLAB_MAX_Y, 0], max: [1, 1, 0.5F] }
    NegZ => { min: [0, SLAB_MAX_Y, 0.5F], max: [1, 1, 1] }
  }
  [
    { box: Slab::box(0), texture: PosY, shade: 1.0F, uv: None },
    { box: upper, texture: PosY, shade: 1.0F, uv: None },
  ]
}

///|
let stairs_variants : Array[Array[BoxPart]] = [
  HorizontalFacing::PosX, NegX, PosZ, NegZ,
].map(stairs_parts)

///|
let stairs_bounds : Array[Array[@shape.Box]] = stairs_variants.map(part_bounds)

///|
pub fn stairs_boxes(state : UInt32) -> Array[@shape.Box] {
  stairs_bounds[state.reinterpret_as_int()]
}

///|
pub let stairs_model : @shape.Model = box_model(stairs_variants)
