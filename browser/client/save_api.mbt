///|
/// A failed launch or a Design session must not expose the previous game's encoder.
pub fn clear_save_api() -> Unit {
  @ffi.global_set("mcEncodeGameSave", @ffi.JsValue::undefined())
}

///|
/// Save-slot integration for play sessions.
fn register_save_api(game : GameRuntime) -> Unit {
  @ffi.cast_global_set("mcEncodeGameSave", (now : Double) => {
    game.save_snapshot(now)
  })
}
