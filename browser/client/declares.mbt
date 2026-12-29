///|
/// One world-runtime tick's complete output. The browser turns this into WebGPU
/// resource mutations and DOM/HUD updates. It never derives world state on
/// its own.
pub struct GameFrame {
  chunk : @chunk.ChunkRenderFrame
  player : @player.PlayerSnapshot
  inventory : InventoryView
  render_distance : Int32
  sunlight : Sunlight
}

///|
/// Owns the full CPU-side game runtime: chunk streaming/lighting, the player,
/// inventory, and mobs. Browser code feeds it intents and executes the
/// commands and snapshots it emits.
pub struct GameRuntime {
  world : @level.World
  chunk_runtime : @chunk.ChunkRuntime
  player_runtime : @player.PlayerRuntime
  mob_runtime : @mob.MobRuntime
}
