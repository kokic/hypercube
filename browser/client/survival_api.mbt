///|
/// Publish player health, food, breath, and death APIs.
pub fn register_survival_api(game : GameRuntime) -> Unit {
  @ffi.cast_global_set("mcPlayerMaxHealth", @player.MAX_HEALTH)
  @ffi.cast_global_set("mcPlayerMaxHunger", @player.MAX_HUNGER)
  @ffi.cast_global_set("mcPlayerMaxAir", @player.MAX_AIR)
  @ffi.cast_global_set("mcPlayerVitalsSnapshot", () => {
    game.player_runtime.vitals()
  })
  @ffi.cast_global_set("mcApplyPlayerDamage", (amount : Double) => {
    let player = game.player_runtime.apply_damage(amount)
    if player.dead {
      game.close_inventory()
    }
    player
  })
  @ffi.cast_global_set("mcHealPlayer", (amount : Double) => {
    game.player_runtime.heal(amount)
  })
  @ffi.cast_global_set("mcRespawnPlayer", () => {
    game.close_inventory()
    game.player_runtime.respawn()
  })
}
