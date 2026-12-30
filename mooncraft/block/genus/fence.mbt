///|
pub fn HorizontalFacing::rail_bit(self : HorizontalFacing) -> UInt32 {
  1U << self.state().reinterpret_as_int()
}

///|
fn fence_parts(rails : UInt32) -> Array[BoxPart] {
  let parts : Array[BoxPart] = []
  fn part(
    x0 : Float,
    x1 : Float,
    y0 : Float,
    y1 : Float,
    z0 : Float,
    z1 : Float,
  ) -> Unit {
    let box = @shape.Box::{
      min: [x0 / 16, y0 / 16, z0 / 16],
      max: [x1 / 16, y1 / 16, z1 / 16],
    }
    parts.push({ box, texture: PosX, shade: 1.0F, uv: None })
  }

  part(6, 10, 0, 16, 6, 10)
  for direction in [HorizontalFacing::PosX, NegX, PosZ, NegZ] {
    guard (rails & direction.rail_bit()) != 0 else { continue }
    for bottom in [3.0F, 11.0F] {
      let top = bottom + 3.0F
      match direction {
        PosX => part(10, 16, bottom, top, 7, 9)
        NegX => part(0, 6, bottom, top, 7, 9)
        PosZ => part(7, 9, bottom, top, 10, 16)
        NegZ => part(7, 9, bottom, top, 0, 6)
      }
    }
  }
  parts
}

///|
let fence_variants : Array[Array[BoxPart]] = Array::makei(16, mask => {
  fence_parts(mask.reinterpret_as_uint())
})

///|
let fence_bounds : Array[Array[@shape.Box]] = fence_variants.map(part_bounds)

///|
pub fn fence_boxes(state : UInt32) -> Array[@shape.Box] {
  fence_bounds[state.reinterpret_as_int()]
}

///|
pub let fence_model : @shape.Model = box_model(fence_variants)
