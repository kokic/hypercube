///|
/// Unsupported records remain in storage but cannot start a play session.
pub fn decode_save_payload(text : String) -> SavePayload? {
  try {
    let payload : SavePayload = @json.from_json(@json.parse(text))
    guard payload.version == SAVE_SCHEMA_VERSION else { None }
    let world = payload.world
    if world.world_type is Design {
      return None
    }
    guard world.world_type.resolve_height(world.height) == world.height else {
      None
    }
    guard payload.player.position.length() == 3 else { None }
    let inventory = payload.inventory
    guard @player.game_modes.contains(inventory.game_mode) &&
      inventory.hotbar_slots.length() == @player.HOTBAR_SLOT_COUNT &&
      @player.clamp_hotbar_index(inventory.selected_hotbar_index) ==
      inventory.selected_hotbar_index else {
      None
    }
    for slot in inventory.hotbar_slots {
      if slot is Some(held) {
        match @item.Category::from_tag(held.category) {
          Some(Block) => {
            guard @block.lookup_by_name(held.name) is Some({ category: Block, .. }) else {
              return None
            }
          }
          Some(Item) => {
            guard @item.lookup_by_name(held.name) is Some({ category: Item, .. }) else {
              return None
            }
          }
          _ => return None
        }
      }
    }
    // Restoring an unknown block state would silently replace it with air.
    for delta in payload.block_deltas {
      guard @block.lookup_by_name(delta.id) is Some(_) else { return None }
    }
    // EntityRuntime restores by ID, so duplicates would overwrite one another.
    let ids = @hashset.from_iter(payload.entities.iter().map(entity => entity.id))
    guard ids.length() == payload.entities.length() else { None }
    let ticks = payload.day_ticks()
    guard ticks >= 0.0 && ticks < @level.DAY_TICKS.to_double() else { None }
    Some(payload)
  } catch {
    _ => None
  }
}

///|
/// Decode the summary a save slot needs without exposing the full payload.
pub fn decode_save_summary(text : String) -> SaveSummary? {
  guard decode_save_payload(text) is Some(payload) else { None }
  Some({
    seed: payload.world.seed,
    world_type: @level.world_type_name(payload.world.world_type),
    height: payload.world.height,
    saved_at: payload.saved_at,
    block_delta_count: payload.block_deltas.length(),
  })
}
