///|
/// Block access, raycast, and block-use actions.
fn register_world_api(game : GameRuntime) -> Unit {
  @ffi.cast_global_set("mcSampleWorldLight", (
    x : Double,
    y : Double,
    z : Double,
    sky_scale : Float,
  ) => {
    let wx = x.floor().to_int()
    let wy = y.floor().to_int()
    let wz = z.floor().to_int()
    let light = game.chunk_runtime.light_at(wx, wy, wz)
    let held = game.chunk_runtime.held_light_at(wx, wy, wz)
    let sky = @util.light_level_scale(@util.sky_light(light)) * sky_scale
    let block = @util.light_level_scale(@util.block_light(light).max(held))
    sky.max(block)
  })
  @ffi.cast_global_set("mcSetDebrisPalette", (name, rgba, first, stride, w, h) => {
    game.set_debris_palette(name, rgba, first, stride, w, h)
  })
  let mut surface : @chunk.BlockSurface? = None
  @ffi.cast_global_set("mcPlayerView", (delta : Double, clearance : Double) => {
    let view = game.player_view(delta, clearance, surface)
    surface = view.mining.map(mining => mining.surface)
    view
  })
  @ffi.cast_global_set("mcStopMining", () => {
    game.mining = Released
  })
  @ffi.cast_global_set("mcCancelSecondary", () => game.player_runtime.release_secondary())
  @ffi.cast_global_set("mcReleaseSecondary", () => {
    game.player_runtime.finish_secondary((charge, recoverable) => {
      game.launch_arrow(charge, recoverable)
    })
  })
  @ffi.cast_global_set("mcDropSelected", () => {
    game.player_runtime.release_secondary()
    if game.player_runtime.drop_selected() is Some(drop) {
      game.dropped_items.push(drop)
      game.fishing = None
      game.mining = Released
      game.hand_action = None
    }
  })
  @ffi.cast_global_set("mcInteract", (secondary : Bool, play : (Sound) -> Unit) => {
    game.interact(secondary)
    game.play_sounds(play)
    game.inventory_view()
  })
}
