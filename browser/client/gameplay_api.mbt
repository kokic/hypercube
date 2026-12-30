///|
pub struct BoxView {
  min : FixedArray[Float]
  max : FixedArray[Float]
}

///|
pub struct BlockBoundsView {
  boxes : FixedArray[BoxView]
}

///|
fn block_bounds_view(boxes : Array[@shape.Box]) -> BlockBoundsView {
  {
    boxes: FixedArray::makei(boxes.length(), i => {
      let box = boxes[i]
      {
        min: FixedArray::from_array(box.min),
        max: FixedArray::from_array(box.max),
      }
    }),
  }
}

///|
fn register_gameplay_api(game : GameRuntime) -> Unit {
  let world = game.world
  let chunks = game.chunk_runtime
  fn bounds(id : @schema.InternalID, x : Int32, y : Int32, z : Int32) -> @block.Bounds? {
    @block.lookup_by_internal_id(id).map(block => {
      @level.bounds_at(block, chunks.chunk_map, chunks.chunk_size, x, y, z)
    })
  }

  @ffi.cast_global_set(
    "mcTorchShapeBoxByState",
    @genus.Torch::shape_box_by_state,
  )
  @ffi.cast_global_set(
    "mcCollectBlockLightInfo", @block.collect_block_light_info,
  )
  @ffi.cast_global_set("mcGetInternalIdByName", @block.name_to_internal_id)
  @ffi.cast_global_set("mcBlockIsSelectable", @block.Block::is_selectable)
  @ffi.cast_global_set("mcCanPlaceBlock", (id : UInt32, x : Int32, y : Int32, z : Int32) => {
    game.player_runtime.interaction(world).fits(id, x, y, z)
  })
  @ffi.cast_global_set("mcGetBlockShapeDesc", (id : UInt32, x : Int32, y : Int32, z : Int32) => {
    bounds(id, x, y, z).map(b => block_bounds_view(b.collision_boxes()))
  })
  // Neighbours can change the shape without changing the target's ID or position.
  let outlines : Map[Array[@shape.Box], Array[Float]] = Map([])
  @ffi.cast_global_set("mcGetBlockOutlineLines", (id : UInt32, x : Int32, y : Int32, z : Int32) => {
    guard bounds(id, x, y, z) is Some(target) else { None }
    let boxes = target.outline_boxes()
    guard !boxes.is_empty() else { None }
    Some(outlines.get_or_init(boxes, () => outline_lines(boxes)))
  })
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
