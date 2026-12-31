///|
/// Build the player, chunk, and game runtimes wired to the world.
fn GameRuntime::new(
  world : @level.World,
  chunk_data : Array[UInt32],
  mode : LaunchMode,
) -> GameRuntime raise @player.RestoreError {
  let mob_runtime = @mob.MobRuntime::new()
  if mode is NewGame(_) {
    mob_runtime.install_default_demo(world)
  }
  let (spawn_chunk_x, spawn_chunk_z) = world.spawn_chunk_xz()
  let chunk_runtime = @chunk.ChunkRuntime::new(
    world,
    chunk_data,
    spawn_chunk_x~,
    spawn_chunk_z~,
  )
  let spawn = @player.compute_spawn_position(
    chunk_runtime.chunk_map(),
    @level.CHUNK_X_SIZE,
    @util.floor_div(world.min_y(), @level.CHUNK_X_SIZE),
    @util.floor_div(world.max_y(), @level.CHUNK_X_SIZE),
    spawn_chunk_x,
    spawn_chunk_z,
    @player.SPAWN_LOCAL_X,
    @player.SPAWN_LOCAL_Z,
    @player.SPAWN_SURFACE_OFFSET,
    @player.SPAWN_FALLBACK_Y,
  )
  let inventory = match mode {
    NewGame(start) => @player.PlayerInventoryRuntime::new(start)
    Resume(save) =>
      @player.PlayerInventoryRuntime::from_snapshot(save.inventory())
    Design => @player.PlayerInventoryRuntime::new(Creative)
  }
  let player_runtime = @player.PlayerRuntime::new(
    chunk_runtime.chunk_map(),
    @level.CHUNK_X_SIZE,
    world.min_y(),
    inventory,
    spawn.position,
    @player.SPAWN_YAW,
    @player.SPAWN_PITCH,
  )
  let game : GameRuntime = {
    world,
    chunk_runtime,
    player_runtime,
    dropped_items: [],
    // The shot spends ammunition on release. Only actual drops survive a reload.
    arrows: [],
    gait: PlayerGait::standing(),
    swim: None,
    hand_action: None,
    mining: Released,
    fishing: None,
    inventory_panel: Backpack,
    interaction_hint: None,
    ground_trail: @player.GroundTrail::new(),
    sounds: [],
    precipitation: PrecipitationBatch::new(),
    mob_runtime,
    debris_palettes: Map([]),
    perspective: FirstPerson,
  }
  if mode is Resume(save) {
    game.load_save(save)
  }
  game
}
