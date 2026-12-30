///|
/// Publish world-independent configuration before any JS module accesses
/// `globalThis.mc*` globals (e.g., IndexedDB reads `mcSaveSchemaVersion`).
#export_name("initializeGlobalConstants")
pub fn initialize_global_constants() -> Unit {
  @ffi.cast_global_set(
    "mcInfiniteWorldMinHeight",
    @level.INFINITE_WORLD_MIN_HEIGHT,
  )
  @ffi.cast_global_set(
    "mcInfiniteWorldMaxHeight",
    @level.INFINITE_WORLD_MAX_HEIGHT,
  )
  @ffi.cast_global_set(
    "mcInfiniteWorldDefaultHeight",
    @level.INFINITE_WORLD_DEFAULT_HEIGHT,
  )

  @ffi.cast_global_set("mcUpdateLabel", "1:10")
  @ffi.cast_global_set("mcSaveSchemaVersion", @save.SAVE_SCHEMA_VERSION)
  @ffi.cast_global_set("mcChunkSize", @level.CHUNK_X_SIZE)
  @ffi.cast_global_set("mcRenderDistance", @chunk.DEFAULT_CHUNK_RENDER_DISTANCE)
  @ffi.cast_global_set("mcChunkGenPerFrame", @chunk.CHUNK_GENERATION_BUDGET)
  @ffi.cast_global_set("mcMeshBuildPerFrame", @chunk.CHUNK_MESH_BUDGET)
  @ffi.cast_global_set("mcChunkSectionSize", @chunk.CHUNK_SECTION_SIZE)
  @ffi.cast_global_set("mcDebugChunkGen", false)
  @ffi.cast_global_set("mcDebugSolid", false)
  @ffi.cast_global_set("mcUseFixedLight", @level.USE_FIXED_LIGHT)
  @ffi.cast_global_set("mcFov", 60)
  @ffi.cast_global_set("mcInventoryGridX", @player.INVENTORY_GRID_X)
  @ffi.cast_global_set("mcInventoryGridY", @player.INVENTORY_GRID_Y)
  @ffi.cast_global_set("mcAirInternalId", @schema.AIR_ID)
  @ffi.cast_global_set("mcAirName", @schema.AIR_NAME)
  @ffi.cast_global_set("mcSpawnChunkX", @player.SPAWN_CHUNK_X)
  @ffi.cast_global_set("mcSpawnChunkZ", @player.SPAWN_CHUNK_Z)
  @ffi.cast_global_set("mcSpawnLocalX", @player.SPAWN_LOCAL_X)
  @ffi.cast_global_set("mcSpawnLocalZ", @player.SPAWN_LOCAL_Z)
  @ffi.cast_global_set("mcSpawnSurfaceOffset", @player.SPAWN_SURFACE_OFFSET)
  @ffi.cast_global_set("mcSpawnFallbackY", @player.SPAWN_FALLBACK_Y)
  @ffi.cast_global_set("mcSpawnYaw", @player.SPAWN_YAW)
  @ffi.cast_global_set("mcSpawnPitch", @player.SPAWN_PITCH)
  @ffi.cast_global_set(
    "mcOakLeavesDefaultTint",
    FixedArray::from_array(@block_genus.default_tint),
  )
}

///|
/// The first entry is the default for new worlds without an explicit mode.
#export_name("getStartingGameModes")
pub fn get_starting_game_modes() -> FixedArray[String] {
  @player.starting_game_mode_names()
}

///|
#export_name("launchNewGame")
pub fn launch_new_game(
  seed : UInt32,
  world_type_name : String,
  height : Int32,
  game_mode : String,
) -> Bool {
  @client.clear_save_api()
  guard @player.StartingGameMode::parse(game_mode) is Some(mode) else { false }
  match @level.world_type_from_name(world_type_name) {
    None | Some(Design) => false
    Some(Infinite as kind) if kind.resolve_height(height) != height => false
    Some(world_type) => {
      let world = @level.World::new(seed~, world_type~, height~)
      launch_world(world, NewGame(mode))
      true
    }
  }
}

///|
/// Reject an unrestorable save before creating or publishing any runtime.
#export_name("launchSavedGame")
pub fn launch_saved_game(
  expected_seed : UInt32,
  expected_type : String,
  expected_height : Int32,
  text : String,
) -> Bool {
  @client.clear_save_api()
  guard @save.decode_save_payload(text) is Some(save) else { false }
  guard save.matches_world(expected_seed, expected_type, expected_height) else {
    false
  }
  let { seed, world_type, height, .. } = save.world
  let world = @level.World::new(seed~, world_type~, height~)
  launch_world(world, Resume(save))
  true
}

///|
/// Launch the developer-only Design world: an empty canvas with no demo
/// entities and no save-slot integration. Blueprints are the only persistence.
#export_name("launchDesigner")
pub fn launch_designer() -> Unit {
  @client.clear_save_api()
  let world = @level.World::new(seed=0U, world_type=Design)
  launch_world(world, Design)
}

///|
/// The menu reads summaries before a session exists.
#export_name("decodeSaveSummary")
pub fn decode_save_summary(text : String) -> @save.SaveSummary? {
  @save.decode_save_summary(text)
}

///|
fn launch_world(world : @level.World, mode : @client.LaunchMode) -> Unit {
  let initial_chunk = world.generate_chunk(0, 0, 0)
  @client.register_gameplay_api(world)
  @client.register_runtime_api(world, initial_chunk.tile_map, mode)
}
