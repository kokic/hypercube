///|
/// Parse a palette entry `"base"` or `"base:state"` into (base name, state).
fn parse_palette_entry(entry : String) -> (String, UInt32)? {
  match entry.split(":").to_array() {
    [name] => Some((name.to_owned(), 0U))
    [name, suffix] => {
      let state = @string.parse_uint(suffix) catch { _ => return None }
      Some((name.to_owned(), state))
    }
    _ => None
  }
}

///|
/// Mirror local Z before turning +X toward +Z, for both offsets and directions.
fn transform_offset(
  ox : Int32,
  oz : Int32,
  quarters : Int32,
  mirror : Bool,
) -> (Int32, Int32) {
  let oz = if mirror { -oz } else { oz }
  match quarters {
    1 => (-oz, ox)
    2 => (-ox, -oz)
    3 => (oz, -ox)
    _ => (ox, oz)
  }
}

///|
/// Slabs encode the occupied half and torches the supporting side, not a facing.
/// Only the four horizontal states participate in the signed direction mapping.
fn remap_state(block : @block.Block, quarters : Int32, mirror : Bool) -> UInt32 {
  let state = match block.shape {
    Door(door) => door.direction.state()
    Stairs(stair) => stair.direction.state()
    FenceGate(panel) | Trapdoor(panel) => panel.direction.state()
    _ => block.state
  }
  let (pos_x, neg_x, pos_z, neg_z) = match block.facing {
    @block.Facing::Horizontal => (0U, 1U, 2U, 3U)
    @block.Facing::Six => (0U, 1U, 4U, 5U)
    @block.Facing::Axis =>
      return match (quarters, state) {
        (1 | 3, 1) => 2
        (1 | 3, 2) => 1
        _ => state
      }
    @block.Facing::None =>
      match block.shape {
        @block.Shape::VerticalSlab => (1U, 0U, 3U, 2U)
        @block.Shape::Torch
        | @block.Shape::RedstoneTorch
        | @block.Shape::RedstoneTorchClassic => (4U, 3U, 2U, 1U)
        _ => return state
      }
  }
  let (x, z) = if state == pos_x {
    (1, 0)
  } else if state == neg_x {
    (-1, 0)
  } else if state == pos_z {
    (0, 1)
  } else if state == neg_z {
    (0, -1)
  } else {
    return state
  }
  let direction : @genus.HorizontalFacing = match
    transform_offset(x, z, quarters, mirror) {
    (1, 0) => PosX
    (-1, 0) => NegX
    (0, 1) => PosZ
    _ => NegZ
  }
  match block.shape {
    Door(door) => {
      let door = if mirror {
        { ..door, right_hinge: !door.right_hinge, }
      } else {
        door
      }
      let turned = { ..door, direction, }
      turned.state()
    }
    FenceGate(panel) | Trapdoor(panel) => panel.state(direction~)
    Stairs(stair) => stair.state(direction~)
    _ =>
      match direction {
        PosX => pos_x
        NegX => neg_x
        PosZ => pos_z
        NegZ => neg_z
      }
  }
}

///|
/// Place a blueprint into the world at (wx, wy, wz) aligned to its anchor.
/// `set_block` receives world coords and a resolved internal id.
pub fn place_blueprint(
  bp : Blueprint,
  set_block : (Int32, Int32, Int32, UInt32) -> Unit,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  rotation~ : Int32 = 0,
  mirror~ : Bool = false,
) -> Result[Unit, String] {
  let quarters = rotation & 3
  // Only referenced entries participate in a placement. Resolve each once
  // before invoking the first potentially destructive callback.
  let ids = Array::make(bp.palette.length(), None)
  for idx in bp.cells {
    guard idx != -1 else { continue }
    guard idx >= 0 && idx < ids.length() else {
      return Err("Invalid blueprint palette index")
    }
    guard ids[idx] is None else { continue }
    let entry = bp.palette[idx]
    guard parse_palette_entry(entry) is Some((name, state)) &&
      @block.lookup_by_name(name) is Some(block) &&
      @block.lookup_by_internal_id(block.internal_id(state~)) is Some(variant) &&
      variant.state == state else {
      return Err("Invalid blueprint block: \{entry}")
    }
    let state = remap_state(variant, quarters, mirror)
    ids[idx] = Some(block.internal_id(state~))
  }
  for y in 0..<bp.height() {
    for z in 0..<bp.depth() {
      for x in 0..<bp.width() {
        let idx = bp.cell(x, y, z)
        if idx == -1 {
          continue
        }
        let (ox, oz) = transform_offset(
          x - bp.anchor[0],
          z - bp.anchor[2],
          quarters,
          mirror,
        )
        let oy = y - bp.anchor[1]
        set_block(wx + ox, wy + oy, wz + oz, ids[idx].unwrap())
      }
    }
  }
  Ok(())
}

///|
/// Decode blueprint JSON text then place it. Invalid text returns an error.
pub fn place_blueprint_text(
  set_block : (Int32, Int32, Int32, UInt32) -> Unit,
  text : String,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  rotation~ : Int32 = 0,
  mirror~ : Bool = false,
) -> Result[Unit, String] {
  match Blueprint::decode(text) {
    None => Err("invalid blueprint JSON")
    Some(bp) => place_blueprint(bp, set_block, wx, wy, wz, rotation~, mirror~)
  }
}
