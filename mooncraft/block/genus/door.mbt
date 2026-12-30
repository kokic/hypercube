///|
pub(all) struct Door {
  direction : HorizontalFacing
  is_open : Bool
  is_upper : Bool
  right_hinge : Bool
}

///|
/// The low two bits are the unmodified horizontal placement state.
pub fn Door::state(self : Door) -> UInt32 {
  let open = if self.is_open { 4U } else { 0U }
  let upper = if self.is_upper { 8U } else { 0U }
  let right = if self.right_hinge { 16U } else { 0U }
  self.direction.state() + open + upper + right
}

///|
pub fn Door::unique_name(self : Door, base : String) -> String {
  if self.state() == 0 {
    return base
  }
  let facing = match self.direction {
    PosX => "x_pos"
    NegX => "x_neg"
    PosZ => "z_pos"
    NegZ => "z_neg"
  }
  let open = if self.is_open { "_open" } else { "" }
  let upper = if self.is_upper { "_upper" } else { "" }
  let right = if self.right_hinge { "_right" } else { "" }
  "\{base}:\{facing}\{open}\{upper}\{right}"
}

///|
pub let doors : Array[Door] = {
  let variants : Array[Door] = []
  for right_hinge in [false, true] {
    for is_upper in [false, true] {
      for is_open in [false, true] {
        for direction in [HorizontalFacing::PosX, NegX, PosZ, NegZ] {
          variants.push({ direction, is_open, is_upper, right_hinge, })
        }
      }
    }
  }
  variants
}

///|
/// Sixteenths from the front and from the hinge. Looking at the +X front,
/// the left hinge is at +Z. Turning about (14.5, 14.5) puts the front
/// towards the passage, with the latch at the far end of the open leaf.
fn Door::point(self : Door, depth : Float, across : Float) -> (Float, Float) {
  let x = if self.is_open { 16.0F - across } else { 16.0F - depth }
  let z = if self.is_open { 13.0F + depth } else { 16.0F - across }
  let z = if self.right_hinge { 16.0F - z } else { z }
  match self.direction {
    PosX => (x / 16, z / 16)
    NegX => (1.0F - x / 16, 1.0F - z / 16)
    PosZ => (1.0F - z / 16, x / 16)
    NegZ => (z / 16, 1.0F - x / 16)
  }
}

///|
fn Door::parts(self : Door) -> Array[WoodPart] {
  let parts : Array[WoodPart] = []
  fn part(
    front : Float,
    back : Float,
    start : Float,
    end : Float,
    bottom : Float,
    top : Float,
    shade : Float,
  ) -> Unit {
    let (x0, z0) = self.point(front, start)
    let (x1, z1) = self.point(back, end)
    let box = @shape.Box::{
      min: [x0.min(x1), bottom / 16, z0.min(z1)],
      max: [x0.max(x1), top / 16, z0.max(z1)],
    }
    parts.push({ box, texture: PosX, shade, })
  }

  fn panel(start : Float, end : Float, bottom : Float, top : Float) -> Unit {
    part(0.25F, 0.75F, start, end, bottom, top, 1)
    part(2.25F, 2.75F, start, end, bottom, top, 1)
  }

  part(0.75F, 2.25F, 0, 16, 0, 16, 0.75F)
  if self.is_upper {
    panel(2, 7, 1, 13)
    panel(9, 14, 1, 13)
  } else {
    panel(2, 14, 3, 11)
    part(0, 0.75F, 11, 14, 13, 15, 0.32F)
    part(2.25F, 3, 11, 14, 13, 15, 0.32F)
  }
  parts
}

///|
let door_parts : Array[Array[WoodPart]] = doors.map(Door::parts)

///|
let door_bounds : Array[Array[@shape.Box]] = door_parts.map(parts => {
  parts.map(part => part.box)
})

///|
pub fn door_boxes(state : UInt32) -> Array[@shape.Box] {
  door_bounds[state.reinterpret_as_int()]
}

///|
pub let door_model : @shape.Model = wood_model(door_parts)
