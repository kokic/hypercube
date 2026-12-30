///|
pub(all) enum LaunchMode {
  NewGame(@player.StartingGameMode)
  Resume(@save.SavePayload)
  Design
}

///|
/// Create the authoritative CPU-side runtime and publish its stateful API.
pub fn register_runtime_api(
  world : @level.World,
  chunk_data : Array[UInt32],
  mode : LaunchMode,
) -> Bool {
  guard GameRuntime::new(world, chunk_data, mode) is Some(game) else { false }
  register_gameplay_api(world)
  register_render_api(game)
  register_world_api(game)
  register_player_api(game)
  register_survival_api(game)
  register_game_tick_api(game)
  match mode {
    NewGame(_) | Resume(_) => register_save_api(game)
    Design => ()
  }
  register_command_api(game)
  register_designer_api(game, mode)
  true
}

///|
/// Per-frame game simulation and block-change bookkeeping.
fn register_game_tick_api(game : GameRuntime) -> Unit {
  @ffi.cast_global_set("mcTickGame", (
    registry : @block.RenderRegistry,
    delta : Double,
    play : (Sound) -> Unit,
  ) => {
    let frame = game.tick(registry, delta)
    game.play_sounds(play)
    frame
  })
}
