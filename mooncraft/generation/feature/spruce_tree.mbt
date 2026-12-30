///|
pub fn place_spruce_tree(
  set_block : (Int32, Int32, Int32, UInt32) -> Unit,
  center_x : Int32,
  base_y : Int32,
  center_z : Int32,
  log : @block.Block,
  seed : UInt32,
) -> Unit {
  let leaves = @block.lookup_by_name("classic.spruce_leaves").unwrap().internal_id()
  let trunk = log.internal_id()
  let bare = match feature_noise(seed, center_x, base_y, center_z, 17) {
    p if p < -0.4 => 2
    p if p < 0.4 => 3
    _ => 4
  }
  let crown = base_y + bare + 1
  let tip = crown + 6
  for y in (base_y + 1)..<tip {
    set_block(center_x, y, center_z, trunk)
  }
  // Clip each layer by both radius and Manhattan reach to taper the boughs.
  fn whorl(y : Int32, radius : Int32, reach : Int32) -> Unit {
    for dx in -radius..<=radius {
      for dz in -radius..<=radius {
        let distance = dx.abs() + dz.abs()
        guard distance > 0 && distance <= reach else { continue }
        set_block(center_x + dx, y, center_z + dz, leaves)
      }
    }
  }
  whorl(crown, TREE_CANOPY_RADIUS, 3)
  whorl(crown + 1, 1, 2)
  whorl(crown + 2, TREE_CANOPY_RADIUS, 2)
  whorl(crown + 3, 1, 1)
  whorl(crown + 4, 1, 2)
  whorl(crown + 5, 1, 1)
  set_block(center_x, tip, center_z, leaves)
}
