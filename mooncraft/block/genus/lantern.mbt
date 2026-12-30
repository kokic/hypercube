///|
fn lantern_parts(hanging~ : Bool) -> Array[BoxPart] {
  let parts : Array[BoxPart] = []
  let lift = if hanging { 2.0F } else { 0.0F }
  fn part(
    x0 : Float,
    x1 : Float,
    y0 : Float,
    y1 : Float,
    z0 : Float,
    z1 : Float,
    texture : @shape.FaceName,
    shade : Float,
  ) -> Unit {
    let box = @shape.Box::{
      min: [x0 / 16, (y0 + lift) / 16, z0 / 16],
      max: [x1 / 16, (y1 + lift) / 16, z1 / 16],
    }
    // Side = forged frame, bottom = brass trim, top = the lit tip only.
    let uv = if texture is PosY {
      let (u0, v0, u1, v1) = torch_uv_top
      Some((u0, v1, u1, v0))
    } else {
      None
    }
    parts.push({ box, texture, shade, uv })
  }

  part(4, 12, 0, 1, 4, 12, PosX, 0.65F)
  part(4, 12, 1, 1.5F, 4, 12, NegY, 0.82F)
  for x in [4.0F, 11.0F] {
    for z in [4.0F, 11.0F] {
      part(x, x + 1, 1.5F, 7.5F, z, z + 1, PosX, 0.9F)
    }
  }
  part(5, 11, 1.5F, 7.5F, 5, 11, PosY, 1.45F)
  part(4, 12, 7.5F, 8, 4, 12, NegY, 0.82F)
  part(3.5F, 12.5F, 8, 9, 3.5F, 12.5F, PosX, 0.6F)
  part(5, 11, 9, 10, 5, 11, PosX, 1.1F)
  for x in [5.5F, 9.5F] {
    part(x, x + 1, 10, 12, 7.5F, 8.5F, PosX, 0.8F)
  }
  part(5.5F, 10.5F, 12, 13, 7.5F, 8.5F, PosX, 0.8F)
  if hanging {
    part(6.5F, 9.5F, 13, 14, 7, 9, NegY, 0.72F)
  }
  parts
}

///|
let lantern_variants : Array[Array[BoxPart]] = [
  lantern_parts(hanging=false),
  lantern_parts(hanging=true),
]

///|
let lantern_bounds : Array[Array[@shape.Box]] = lantern_variants.map(part_bounds)

///|
pub fn lantern_boxes(state : UInt32) -> Array[@shape.Box] {
  lantern_bounds[state.reinterpret_as_int()]
}

///|
pub let lantern_model : @shape.Model = box_model(lantern_variants)
