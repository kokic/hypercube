///|
/// One world-runtime tick's complete output. The browser turns this into WebGPU
/// resource mutations and DOM/HUD updates. It never derives world state on
/// its own.
pub struct GameFrame {
  chunk : @chunk.ChunkRenderFrame
  held_light : @level.HeldLightVolume?
  player : @player.PlayerSnapshot
  inventory : InventoryView
  interaction_hint : String?
  render_distance : Int32
  sunlight : Sunlight
  overcast : Bool
  precipitation : @ffi.Float32Array
}

///|
/// Owns the full CPU-side game runtime: chunk streaming/lighting, the player,
/// inventory, and mobs. Browser code feeds it intents and executes the
/// commands and snapshots it emits.
pub struct GameRuntime {
  world : @level.World
  chunk_runtime : @chunk.ChunkRuntime
  player_runtime : @player.PlayerRuntime
  priv mut dropped_items : Array[@player.DroppedItem]
  priv mut arrows : Array[FlyingArrow]
  priv mut gait : PlayerGait
  priv mut swim : SwimStroke?
  priv mut hand_action : HandAction?
  priv mut mining : Mining
  priv mut fishing : FishingLine?
  priv mut inventory_panel : InventoryPanel
  priv mut interaction_hint : String?
  priv ground_trail : @player.GroundTrail
  priv sounds : Array[Sound]
  priv precipitation : PrecipitationBatch
  mob_runtime : @mob.MobRuntime
  priv debris_palettes : Map[String, Array[Int32]]
  priv mut perspective : Perspective
}
