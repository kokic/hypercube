///|
fn feature_noise(
  seed : UInt32,
  center_x : Int32,
  base_y : Int32,
  center_z : Int32,
  salt : Int32,
) -> Double {
  let coordinate_seed = seed.reinterpret_as_int() ^
    (center_x * 73856093) ^
    (base_y * 19349663) ^
    (center_z * 83492791) ^
    salt
  @util.Noise::fast(coordinate_seed)
}

///|
/// A destination column must consider roots up to this far beyond its edges.
pub const TREE_CANOPY_RADIUS : Int32 = 2

///|
pub fn place_oak_tree_genus(
  set_block : (Int32, Int32, Int32, UInt32) -> Unit,
  center_x : Int32,
  base_y : Int32,
  center_z : Int32,
  filler_log~ : @block.Block = @block.lookup_by_name("classic.oak_log").unwrap(),
  filler_leaves~ : @schema.InternalID = @block.lookup_by_name("oak_leaves")
    .unwrap()
    .internal_id(),
  fruiting~ : Bool = false,
  seed~ : UInt32 = 0U,
) -> Unit {
  let filler_log_id = filler_log.internal_id()
  let lower_leaf = (lx : Int32, lz : Int32) => {
    if fruiting &&
      feature_noise(seed, center_x + lx, base_y, center_z + lz, 53) < -0.9 {
      @block.lookup_by_name("fruiting_oak_leaves").unwrap().internal_id()
    } else {
      filler_leaves
    }
  }

  //
  let oak_tree = () => {
    // region of elongation
    let elongation = match feature_noise(seed, center_x, base_y, center_z, 17) {
      p if p < 0.0 => 1
      p if p < 0.4 => 2
      p if p < 0.8 => 3
      _ => 4
    }
    for ly in 1..<=elongation {
      set_block(center_x, base_y + ly, center_z, filler_log_id)
    }
    let base_y = base_y + elongation
    for ly in 1..<=6 {
      set_block(center_x, base_y + ly, center_z, filler_log_id)
    }
    for lx in -TREE_CANOPY_RADIUS..<=TREE_CANOPY_RADIUS {
      for lz in -TREE_CANOPY_RADIUS..<=TREE_CANOPY_RADIUS {
        guard !(lx == 0 && lz == 0) else { continue }
        set_block(center_x + lx, base_y + 4, center_z + lz, lower_leaf(lx, lz))
        set_block(center_x + lx, base_y + 5, center_z + lz, filler_leaves)
      }
    }
    for lx in -1..<=1 {
      for lz in -1..<=1 {
        guard !(lx == 0 && lz == 0) else { continue }
        set_block(center_x + lx, base_y + 6, center_z + lz, filler_leaves)
      }
    }
    cross_leaves(set_block, center_x, base_y + 7, center_z, filler_leaves)
  }

  //
  let small_fancy_oak = () => {
    for ly in 1..<=4 {
      set_block(center_x, base_y + ly, center_z, filler_log_id)
    }
    for lx in -TREE_CANOPY_RADIUS..<=TREE_CANOPY_RADIUS {
      for lz in -TREE_CANOPY_RADIUS..<=TREE_CANOPY_RADIUS {
        guard !(lx == 0 && lz == 0) else { continue }
        guard !(lx.abs() == TREE_CANOPY_RADIUS && lz.abs() == TREE_CANOPY_RADIUS) else {
          continue
        }
        set_block(center_x + lx, base_y + 2, center_z + lz, lower_leaf(lx, lz))
        set_block(center_x + lx, base_y + 3, center_z + lz, filler_leaves)
        set_block(center_x + lx, base_y + 4, center_z + lz, filler_leaves)
      }
    }
    cross_leaves(set_block, center_x, base_y + 5, center_z, filler_leaves)
  }

  //
  let tiny_fancy_oak = () => {
    for ly in 1..<=4 {
      set_block(center_x, base_y + ly, center_z, filler_log_id)
    }
    for lx in -1..<=1 {
      for lz in -1..<=1 {
        guard !(lx == 0 && lz == 0) else { continue }
        set_block(center_x + lx, base_y + 2, center_z + lz, lower_leaf(lx, lz))
        set_block(center_x + lx, base_y + 3, center_z + lz, filler_leaves)
        set_block(center_x + lx, base_y + 4, center_z + lz, filler_leaves)
      }
    }
    cross_leaves(set_block, center_x, base_y + 5, center_z, filler_leaves)
  }

  //
  match feature_noise(seed, center_x, base_y, center_z, 29) {
    p if p < -0.4 => oak_tree()
    p if p < 0.2 => small_fancy_oak()
    _ => tiny_fancy_oak()
  }
}

///|
fn cross_leaves(
  set_block : (Int32, Int32, Int32, UInt32) -> Unit,
  center_x : Int32,
  y : Int32,
  center_z : Int32,
  filler_leaves : @schema.InternalID,
) -> Unit {
  set_block(center_x - 1, y, center_z, filler_leaves)
  set_block(center_x + 1, y, center_z, filler_leaves)
  set_block(center_x, y, center_z - 1, filler_leaves)
  set_block(center_x, y, center_z + 1, filler_leaves)
  set_block(center_x, y, center_z, filler_leaves)
}

///|
pub fn place_fallen_oak_tree(
  set_block : (Int32, Int32, Int32, UInt32) -> Unit,
  center_x : Int32,
  base_y : Int32,
  center_z : Int32,
  filler_log~ : @block.Block = @block.lookup_by_name("classic.oak_log").unwrap(),
  seed~ : UInt32 = 0U,
) -> Unit {
  let amount = match feature_noise(seed, center_x, base_y, center_z, 41) {
    p if p < -0.5 => 4
    p if p < 0.0 => 5
    p if p < 0.5 => 6
    _ => 7
  }
  if feature_noise(seed, center_x, base_y, center_z, 43) >= 0.0 {
    for lx in -3..<=(amount - 3) {
      set_block(
        center_x + lx,
        base_y,
        center_z,
        filler_log.internal_id(state=1),
      )
    }
  } else {
    for lz in -3..<=(amount - 3) {
      set_block(
        center_x,
        base_y,
        center_z + lz,
        filler_log.internal_id(state=2),
      )
    }
  }
}
