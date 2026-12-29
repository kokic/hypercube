///|
/// How the game client is launched.
///
/// `Play` runs a full session (demo entities, save-slot integration).
/// `Design` runs the developer-only Design world: an empty canvas with
/// blueprint-only persistence.
pub(all) enum LaunchMode {
  Play
  Design
}

///|
/// Create the authoritative CPU-side runtime and publish its stateful API.
pub fn register_runtime_api(
  world : @level.World,
  chunk_data : Array[UInt32],
  save : @save.SavePayload?,
  mob_runtime : @mob.MobRuntime,
  mode : LaunchMode,
) -> Unit {
  let game = GameRuntime::new(world, chunk_data, mob_runtime)
  if save is Some(payload) {
    game.load_save(payload)
  }
  register_render_api(game)
  register_world_api(game)
  register_player_api(game)
  register_survival_api(game)
  register_game_tick_api(game)
  match mode {
    LaunchMode::Play => register_save_api(game)
    LaunchMode::Design => ()
  }
  register_command_api(game)
  register_designer_api(game, mode)
}

///|
/// Per-frame game simulation and block-change bookkeeping.
fn register_game_tick_api(game : GameRuntime) -> Unit {
  @ffi.cast_global_set("mcTickGame", (
    registry : @block.RenderRegistry,
    delta : Double,
  ) => game.tick(registry, delta))
}
