///|
/// Collision queries floor world coordinates to signed block indices.
fn is_block_coordinate(value : Double) -> Bool {
  value >= @int.MIN_VALUE.to_double() && value < @int.MAX_VALUE.to_double() + 1.0
}

///|
/// Unsupported records remain in storage but cannot start a play session.
pub fn decode_save_payload(text : String) -> SavePayload? {
  try {
    let json = @json.parse(text, reject_duplicate_keys=true)
    let payload : SavePayload = @json.from_json(json)
    guard payload.version == SAVE_SCHEMA_VERSION else { None }
    let world = payload.world
    if world.world_type is Design {
      return None
    }
    guard world.world_type.resolve_height(world.height) == world.height else {
      None
    }
    guard payload.player.position.length() == 3 else { None }
    fn block_key(x : Int32, y : Int32, z : Int32) -> String {
      "\{x},\{y},\{z}"
    }
    let barrel_blocks : @hashset.HashSet[String] = @hashset.HashSet([])
    for delta in payload.block_deltas {
      // Restoring an unknown block state would silently replace it with air.
      guard @block.lookup_by_name(delta.id) is Some(_) else { return None }
      if delta.id == "barrel" {
        let key = block_key(delta.x, delta.y, delta.z)
        guard barrel_blocks.insert_and_check(key) else { return None }
      }
    }
    // Only placed barrels exist. A conflicting override or one in chunk
    // padding would make its contents unreachable after terrain generation.
    if !barrel_blocks.is_empty() {
      let { world_type, height, .. } = world
      for delta in payload.block_deltas {
        if delta.id == "barrel" {
          guard world_type.can_edit_block(delta.x, delta.y, delta.z, height~) else {
            return None
          }
        } else if barrel_blocks.contains(block_key(delta.x, delta.y, delta.z)) {
          return None
        }
      }
    }
    // Each occupied inventory consumes exactly one matching voxel. The
    // remaining voxels are empty barrels, not missing inventory records.
    for barrel in payload.barrels() {
      let { x, y, z } = barrel.pos
      guard barrel_blocks.remove_and_check(block_key(x, y, z)) else {
        return None
      }
    }
    if payload.dropped_items is Some(items) {
      for drop in items {
        guard is_block_coordinate(drop.x) && is_block_coordinate(drop.y) &&
          is_block_coordinate(drop.z) && drop.has_valid_motion() else {
          return None
        }
      }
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
