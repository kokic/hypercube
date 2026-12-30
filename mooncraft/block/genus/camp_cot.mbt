///|
/// The foot faces the player. Keep the raised bolster outside the centred
/// player's footprint so their feet rest on the fabric in every orientation.
fn camp_cot_parts(direction : HorizontalFacing) -> Array[WoodPart] {
  let parts : Array[WoodPart] = []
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
    let (x0, x1, z0, z1) = match direction {
      PosX => (x0, x1, z0, z1)
      NegX => (16.0F - x1, 16.0F - x0, 16.0F - z1, 16.0F - z0)
      PosZ => (16.0F - z1, 16.0F - z0, x0, x1)
      NegZ => (z0, z1, 16.0F - x1, 16.0F - x0)
    }
    let box = @shape.Box::{
      min: [x0 / 16, y0 / 16, z0 / 16],
      max: [x1 / 16, y1 / 16, z1 / 16],
    }
    parts.push({ box, texture, shade, })
  }

  // Material slots: side = oak frame, top = fabric, bottom = bolster.
  for x in [1.0F, 13.0F] {
    for z in [2.0F, 12.0F] {
      part(x, x + 2, 0, 3, z, z + 2, PosX, 0.75F)
    }
  }
  part(0, 16, 3, 5, 1, 15, PosX, 1)
  part(0, 16, 5, 7, 2, 14, PosY, 1)
  part(0, 3, 7, 9, 4, 12, NegY, 1)
  parts
}

///|
let cot_parts : Array[Array[WoodPart]] = [
  HorizontalFacing::PosX, NegX, PosZ, NegZ,
].map(camp_cot_parts)

///|
let cot_bounds : Array[Array[@shape.Box]] = cot_parts.map(parts => {
  parts.map(part => part.box)
})

///|
pub fn camp_cot_boxes(state : UInt32) -> Array[@shape.Box] {
  cot_bounds[state.reinterpret_as_int()]
}

///|
pub let camp_cot_model : @shape.Model = wood_model(cot_parts)
