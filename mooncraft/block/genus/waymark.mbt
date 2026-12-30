///|
#derive(Eq, Hash)
pub(all) enum Waymark {
  Mine
  Farm
  Dock
}

///|
pub let waymarks : ReadOnlyArray[Waymark] = [Mine, Farm, Dock]

///|
pub fn Waymark::name(self : Waymark) -> String {
  match self {
    Mine => "mine_waymark"
    Farm => "farm_waymark"
    Dock => "dock_waymark"
  }
}

///|
/// Shared by the inlay and the field map. Top row first, bit 8 on the left.
pub fn Waymark::glyph(self : Waymark) -> ReadOnlyArray[Int32] {
  match self {
    Mine => [
      0b011110000,
      0b000111100,
      0b000011110,
      0b000011111,
      0b000110011,
      0b001100001,
      0b011000001,
      0b110000000,
      0b100000000,
    ]
    Farm => [
      0b000010000,
      0b000111000,
      0b010010010,
      0b011010110,
      0b001111100,
      0b010010010,
      0b011010110,
      0b001111100,
      0b000010000,
    ]
    Dock => [
      0b000111000,
      0b000101000,
      0b000111000,
      0b011111110,
      0b000010000,
      0b100010001,
      0b110010011,
      0b011111110,
      0b000111000,
    ]
  }
}

///|
priv struct WaymarkFrame {
  post : BoxPart
  board : BoxPart
}

///|
fn HorizontalFacing::board_part(
  self : HorizontalFacing,
  y0 : Float,
  y1 : Float,
  z0 : Float,
  z1 : Float,
  texture : @shape.FaceName,
) -> BoxPart {
  let box = self.box(7, 10, y0, y1, z0, z1)
  let shade = if texture is PosY { 1.35F } else { 1.0F }
  { box, texture, shade, uv: None }
}

///|
let waymark_frames : ReadOnlyArray[WaymarkFrame] = horizontal_directions.map(
  front => {
    post: { box: front.box(6, 10, 0, 5, 6, 10), texture: PosX, shade: 0.8F, uv: None },
    board: front.board_part(5, 16, 0.5F, 15.5F, PosX),
  },
)

///|
let waymark_bounds : ReadOnlyArray[Array[@shape.Box]] = waymark_frames.map(
  frame => [frame.post.box, frame.board.box],
)

///|
pub fn waymark_boxes(state : UInt32) -> Array[@shape.Box] {
  waymark_bounds[state.reinterpret_as_int()]
}

///|
/// Tile the board faces with flush runs, not decals or extra collision boxes.
/// The right edge of a +X facing board lies towards -Z.
fn Waymark::inlay(self : Waymark, front : HorizontalFacing) -> Array[BoxPart] {
  let parts = [
    front.board_part(5, 16, 0.5F, 2.5F, PosX),
    front.board_part(5, 16, 13.5F, 15.5F, PosX),
    front.board_part(5, 6, 2.5F, 13.5F, NegY),
    front.board_part(15, 16, 2.5F, 13.5F, NegY),
  ]
  for row, bits in self.glyph() {
    let y = Float::from_int(14 - row)
    let line = bits << 1
    fn ink_at(col : Int32) -> Bool {
      (line & (1 << col)) != 0
    }
    for start = 0, end = 1; start < 11; {
      let ink = ink_at(start)
      if end < 11 && ink_at(end) == ink {
        continue start, end + 1
      }
      let z0 = 2.5F + Float::from_int(start)
      let z1 = 2.5F + Float::from_int(end)
      parts.push(front.board_part(y, y + 1, z0, z1, if ink { PosY } else { NegY }))
      continue end, end + 1
    }
  }
  parts
}

///|
pub fn Waymark::model(self : Waymark) -> @shape.Model {
  let inlays = horizontal_directions.map(front => self.inlay(front))
  box_surface_model((info, visit) => {
    let index = info.state.reinterpret_as_int()
    let front = horizontal_directions[index].face()
    let frame = waymark_frames[index]
    for face in @shape.faces {
      visit(frame.post, face, false)
      if face.name.axis_index() == front.axis_index() {
        for part in inlays[index] {
          visit(part, face, false)
        }
      } else {
        visit(frame.board, face, false)
      }
    }
  })
}
