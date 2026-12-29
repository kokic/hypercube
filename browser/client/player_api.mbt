///|
/// Player input, hotbar, and inventory state.
fn register_player_api(game : GameRuntime) -> Unit {
  @ffi.cast_global_set("mcCollectInventoryItems", () => inventory_items)
  @ffi.cast_global_set("mcHotbarSlotCount", @player.HOTBAR_SLOT_COUNT)
  @ffi.cast_global_set("mcClampHotbarIndex", @player.clamp_hotbar_index)
  @ffi.cast_global_set("mcPlayerSnapshot", () => game.player_runtime.snapshot())
  @ffi.cast_global_set("mcSetPlayerMoveIntent", (input : @player.MoveInput) => {
    game.player_runtime.set_move_intent(input)
  })
  @ffi.cast_global_set("mcAddPlayerLookIntent", (yaw : Double, pitch : Double) => {
    game.player_runtime.add_look_intent(yaw, pitch)
  })
  @ffi.cast_global_set("mcPlayerInventorySnapshot", () => game.inventory_view())
  @ffi.cast_global_set("mcSetPlayerGameMode", (mode : String) => {
    ignore(game.player_runtime.set_game_mode(mode))
    game.inventory_view()
  })
  @ffi.cast_global_set("mcTogglePlayerFlight", () => {
    ignore(game.player_runtime.toggle_flight())
  })
  @ffi.cast_global_set("mcSelectPlayerHotbar", (index : Int32) => {
    ignore(game.player_runtime.select_hotbar(index))
    game.inventory_view()
  })
  @ffi.cast_global_set("mcSetPlayerHotbarSlot", (
    index : Int32,
    name : String,
    category : String,
  ) => {
    guard game.player_runtime.inventory_snapshot().game_mode == "creative" else {
      return game.inventory_view()
    }
    if name.is_empty() {
      ignore(game.player_runtime.set_hotbar_slot(index, None))
    } else if ui_items_by_key.contains((name, category)) {
      let slot = @player.HotbarSlot::new(name, category)
      ignore(game.player_runtime.set_hotbar_slot(index, Some(slot)))
    }
    game.inventory_view()
  })
  @ffi.cast_global_set("mcSetPlayerInventoryOpen", (open : Bool) => {
    ignore(game.player_runtime.set_inventory_open(open))
    game.inventory_view()
  })
}
