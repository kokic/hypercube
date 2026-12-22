///|
/// Publish stateless block, item, placement, localization, and biome APIs.
pub fn register_gameplay_api(world : @level.World) -> Unit {
  @ffi.cast_global_set(
    "mcTorchStateFromPlacement",
    @genus.Torch::torch_state_from_placement,
  )
  @ffi.cast_global_set(
    "mcTorchShapeBoxByState",
    @genus.Torch::shape_box_by_state,
  )
  @ffi.cast_global_set(
    "mcCollectBlockLightInfo", @block.collect_block_light_info,
  )
  @ffi.cast_global_set("mcGetInternalIdByName", @block.name_to_internal_id)
  @ffi.cast_global_set("mcBlockIsSelectable", @block.Block::is_selectable)
  @ffi.cast_global_set("mcCanPlaceBlock", @player.can_place_block)
  @ffi.cast_global_set("mcGetBlockShapeDesc", @block.get_shape_desc)
  @ffi.cast_global_set("mcGetBlockOutlineDesc", @block.get_outline_desc)
  @ffi.cast_global_set("mcComputePlacementState", (
    internal_id : UInt32,
    block : Array[Int32],
    previous : Array[Int32],
  ) => @block.compute_placement_state(internal_id, block, previous))
  @ffi.cast_global_set("mcGetItemDisplayName", @i18n.item_display_name)
  @ffi.cast_global_set("mcGetBiomeName", (wx : Int32, wz : Int32) => {
    @biome.name(world.biome_at(wx, wz))
  })
  @ffi.cast_global_set("mcBuildBiomeTintGrid", (
    cx : Int32,
    cz : Int32,
    distance : Int32,
  ) => build_biome_tint_grid(world, cx, cz, distance))
}
