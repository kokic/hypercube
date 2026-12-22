///|
/// Block access, raycast, and block-use actions.
fn register_world_api(game : GameRuntime) -> Unit {
  @ffi.cast_global_set("mcSampleWorldLight", (
    x : Double,
    y : Double,
    z : Double,
  ) => {
    @util.light_level_scale(
      game.chunk_runtime.light_at(
        x.floor().to_int(),
        y.floor().to_int(),
        z.floor().to_int(),
      ),
    )
  })
  @ffi.cast_global_set("mcPlayerView", () => game.player_view())
  @ffi.cast_global_set("mcInteract", (secondary : Bool) => {
    game.interact(secondary)
  })
}
