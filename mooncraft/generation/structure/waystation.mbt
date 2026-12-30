///|
pub const WAYSTATION_SIZE : Int32 = 8

///|
pub const WAYSTATION_TOP : Int32 = 6

///|
/// The entrance faces -Z before rotation. The caller beds the floor and
/// the half-height approach in the terrain; neither needs an air carve here.
pub fn place_waystation(
  set_block : (Int32, Int32, Int32, UInt32) -> Unit,
  quarter_turns : Int32,
) -> Unit {
  let last = WAYSTATION_SIZE - 1
  fn put(x : Int32, y : Int32, z : Int32, id : UInt32) -> Unit {
    match quarter_turns {
      0 => set_block(x, y, z, id)
      1 => set_block(last - z, y, x, id)
      2 => set_block(last - x, y, last - z, id)
      _ => set_block(z, y, last - x, id)
    }
  }

  let stone = @block.lookup_by_name("cobblestone").unwrap().internal_id()
  let step = @block.lookup_by_name("cobblestone_slab").unwrap().internal_id()
  let board = @block.lookup_by_name("oak_planks").unwrap().internal_id()
  let shingle = @block.lookup_by_name("oak_slab").unwrap().internal_id()
  let spruce = @block.lookup_by_name("classic.spruce_log").unwrap()
  let post = spruce.internal_id()
  let x_log = spruce.internal_id(state=1)
  let z_log = spruce.internal_id(state=2)
  let swap_axes = quarter_turns % 2 != 0
  let across = if swap_axes { z_log } else { x_log }
  let along = if swap_axes { x_log } else { z_log }
  let red = @block.lookup_by_name("red_wool").unwrap().internal_id()
  let gold = @block.lookup_by_name("yellow_wool").unwrap().internal_id()

  // A half step meets either possible street level without a jump.
  for x in 3..<=4 {
    put(x, 0, 1, step)
  }
  for z in 2..<=6 {
    for x in 1..<=6 {
      let rim = x == 1 || x == 6 || z == 2 || z == 6
      put(x, 0, z, if rim { stone } else { board })
    }
  }

  for y in 1..<=3 {
    for z in [2, 6] {
      put(1, y, z, post)
      put(5, y, z, post)
    }
    let wall = if y == 1 { stone } else { board }
    put(2, y, 2, wall)
    for x in 2..<=4 {
      put(x, y, 6, wall)
    }
    for z in 3..<=5 {
      if y != 2 || z == 5 {
        put(1, y, z, wall)
      }
    }
  }

  // The outer wall has fallen away, leaving a gap in its stone sill.
  put(6, 1, 2, step)
  put(6, 1, 4, step)
  put(6, 1, 5, stone)
  put(6, 1, 6, stone)
  put(6, 2, 6, step)

  // The roof spans the two transverse beams, not the broken side wall.
  for z in [2, 6] {
    for x in 1..<=5 {
      put(x, 4, z, across)
    }
  }
  for z in 3..<=5 {
    put(1, 4, z, along)
    for x in 2..<=4 {
      put(x, 4, z, board)
    }
  }
  for z in 2..<=6 {
    if z != 3 {
      put(0, 4, z, shingle)
    }
    put(2, 5, z, shingle)
    put(3, 5, z, along)
    if z >= 5 {
      put(4, 5, z, shingle)
    }
  }
  for x in 1..<=4 {
    put(x, 4, last, shingle)
    if x < 4 {
      put(x, 4, 1, shingle)
    }
  }

  // The short outrigger projects the pennant clear of the doorway.
  put(5, 5, 2, along)
  put(5, 5, 1, along)
  for x in 5..<=last {
    put(x, WAYSTATION_TOP, 1, across)
  }
  put(6, 5, 1, red)
  put(last, 5, 1, red)
  put(last, 4, 1, gold)
  put(last, 3, 1, red)
}
