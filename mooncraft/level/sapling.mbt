///|
pub fn grow_oak_sapling(
  world : World,
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  root : @schema.BlockPos,
  player_pos : Array[Double],
  entity_height : Double,
  entity_radius : Double,
  place : (Int32, Int32, Int32, UInt32) -> Unit,
) -> Unit {
  let sapling = @block.lookup_by_name("oak_sapling").unwrap()
  let soil_y = root.y - 1
  guard world.contains_y(soil_y) &&
    get_block_id(chunk_map, size, root.x, root.y, root.z) == Some(sapling.internal_id()) &&
    get_block_id(chunk_map, size, root.x, soil_y, root.z) is Some(soil) &&
    @block.is_plant_soil(soil) else { return }
  let tree : Array[TreeBlock] = []
  @feature.place_oak_tree_genus(
    (x, y, z, id) => tree.push({ x, y, z, id, }),
    root.x,
    soil_y,
    root.z,
    fruiting=true,
    seed=world.seed(),
  )
  // Do not write even the first log until the entire tree fits.
  let actor = BlockInteraction::new(world, chunk_map, size, player_pos~, entity_height~, entity_radius~)
  for cell in tree {
    let { x, y, z, id, } = cell
    let is_root = x == root.x && y == root.y && z == root.z
    guard world.can_edit_block(x, y, z) &&
      (is_root || get_block_id(chunk_map, size, x, y, z) == Some(@schema.AIR_ID)) &&
      actor.fits(id, x, y, z) else {
      return
    }
  }
  for cell in tree {
    let { x, y, z, id, } = cell
    // The oak template can emit a leaf over its own uppermost log.
    if y == root.y || get_block_id(chunk_map, size, x, y, z) == Some(@schema.AIR_ID) {
      place(x, y, z, id)
    }
  }
}
