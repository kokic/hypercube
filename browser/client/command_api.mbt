///|
fn register_command_api(game : GameRuntime) -> Unit {
  @ffi.cast_global_set("mcExecuteCommand", (input : String) => {
    let result = @command.execute_command(
      game.player_runtime,
      game.chunk_runtime,
      game.world,
      game.mob_runtime,
      input,
      crosshair=() => game.aim(game.player_camera()).hit().map(hit => hit.block),
    )
    ignore(game.refresh_fishing())
    ignore(game.refresh_inventory_access())
    FlattenResult::from(result)
  })
  @ffi.cast_global_set("mcCompleteCommand", (input : String) => {
    FixedArray::from_array(@command.complete_command(game.mob_runtime, input))
  })
  @ffi.cast_global_set("mcPlayerCraftRecipes", () => {
    let recipes = @command.inventory_crafts(game.player_runtime)
    FixedArray::from_iter(recipes.filter_map(craft_recipe_view))
  })
  @ffi.cast_global_set("mcCraftPlayerItem", (output : String, maximum : Bool) => {
    if game.inventory_panel is Backpack {
      let quantity : @player.CraftQuantity = if maximum {
        Maximum
      } else {
        Batches(@player.single_batch)
      }
      @command.craft_from_inventory(game.player_runtime, output, quantity)
    }
    game.inventory_view()
  })
  @ffi.cast_global_set("mcTickEntityRuntime", (
    renderer : @gltf.GltfRenderer,
    delta : Double,
  ) => game.mob_runtime.tick(
    renderer, game.chunk_runtime, game.player_runtime, delta,
  ))
}

///|
pub struct FlattenResult {
  success : Bool
  message : String
}

///|
pub fn FlattenResult::from(result : Result[String, String]) -> FlattenResult {
  match result {
    Ok(msg) => { success: true, message: msg, }
    Err(msg) => { success: false, message: msg, }
  }
}
