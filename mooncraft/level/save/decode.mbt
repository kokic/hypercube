///|
/// Collision queries floor world coordinates to signed block indices.
fn is_block_coordinate(value : Double) -> Bool {
  value >= @int.MIN_VALUE.to_double() && value < @int.MAX_VALUE.to_double() + 1.0
}

///|
fn SaveWorld::can_stream_site(self : SaveWorld, pos : @schema.BlockPos) -> Bool {
  @chunk.can_stream_spawn(pos) &&
  self.world_type.can_edit_block(pos.x, pos.y, pos.z, height=self.height)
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
    let position = payload.player.position
    guard position.length() == 3 else { None }
    if payload.player.is_boating() {
      // Saturated block bounds can turn a hull sweep into an empty range.
      // The streaming margin around the water cell also covers the hull.
      guard position.all(is_block_coordinate) else { return None }
      let water = @schema.BlockPos(
        position[0].floor().to_int(),
        position[1].floor().to_int(),
        position[2].floor().to_int(),
      )
      guard world.can_stream_site(water) else { return None }
    }
    if payload.player.camp_spawn() is Some(pos) && !world.can_stream_site(pos) {
      return None
    }
    fn block_key(x : Int32, y : Int32, z : Int32) -> String {
      "\{x},\{y},\{z}"
    }
    let container_blocks : Map[String, @block.Block] = Map([])
    let doors : Map[String, @block.DoorPair] = Map([])
    let attachments : Map[String, @schema.UniqueID] = Map([])
    let supports : Map[String, Array[@block.Attachment]] = Map([])
    // Tilled soil, unlike other supports, never comes from terrain generation.
    let required_farmland : @hashset.HashSet[String] = @hashset.HashSet([])
    let { world_type, height, .. } = world
    for delta in payload.block_deltas {
      // Restoring an unknown block state would silently replace it with air.
      guard @block.lookup_by_name(delta.id) is Some(block) else { return None }
      if block.door_pair() is Some(door) {
        let key = block_key(delta.x, delta.y, delta.z)
        guard !doors.contains(key) else { return None }
        doors[key] = door
      }
      // A saved torch can outlive a previously mined wall. It is still
      // collectible; enforce its support on placement, not on world load.
      if block.attachment() is Some(fixture) && !(fixture is MountedTorch(_)) {
        let { x, y, z, .. } = delta
        let key = block_key(x, y, z)
        let pos = fixture.support(@schema.BlockPos(x, y, z))
        guard !attachments.contains(key) &&
          world_type.can_edit_block(x, y, z, height~) &&
          world_type.can_edit_block(pos.x, pos.y, pos.z, height~) else {
          return None
        }
        attachments[key] = block.name
        let support = block_key(pos.x, pos.y, pos.z)
        supports.get_or_init(support, () => []).push(fixture)
        if fixture is Wheat {
          required_farmland.insert(support)
        }
      }
      if block.container_kind() is Some(_) {
        let key = block_key(delta.x, delta.y, delta.z)
        guard !container_blocks.contains(key) else { return None }
        container_blocks[key] = block
      }
    }
    // Supports may be generated terrain, but explicit overrides must agree
    // with the structures they support regardless of the order of the edits.
    if !container_blocks.is_empty() || !doors.is_empty() || !attachments.is_empty() {
      for delta in payload.block_deltas {
        let { x, y, z, .. } = delta
        let key = block_key(x, y, z)
        if container_blocks.get(key) is Some(block) {
          guard delta.id == block.name && world_type.can_edit_block(x, y, z, height~) else {
            return None
          }
        }
        if attachments.get(key) is Some(name) && name != delta.id {
          return None
        }
        if supports.get(key) is Some(fixtures) {
          let id = @block.name_to_internal_id(delta.id)
          guard fixtures.all(fixture => fixture.supported_by(id)) else {
            return None
          }
          required_farmland.remove(key)
        }
        guard !doors.is_empty() else { continue }
        if doors.get(key) is Some(door) {
          guard world_type.can_edit_block(x, y, z, height~) &&
            @block.lookup_by_name(delta.id) is Some({ shape: Door(_), .. }) &&
            doors.get(block_key(x, door.other_y(y), z)) is Some(other) &&
            door.matches(other) else {
            return None
          }
        }
      }
    }
    guard required_farmland.is_empty() else { return None }
    // Each record consumes one matching voxel. Empty, cold containers
    // need no inventory record.
    for contents in payload.container_inventories() {
      let { x, y, z } = contents.pos()
      guard container_blocks.remove_and_get(block_key(x, y, z)) is Some(block) &&
        block.container_kind() == Some(contents.kind()) else {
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
    if payload.entities.any(entity => entity.kind.is_wild()) {
      return None
    }
    // EntityRuntime restores by ID, so duplicates would overwrite one another.
    let ids = @hashset.from_iter(payload.entities.iter().map(entity => entity.id))
    guard ids.length() == payload.entities.length() else { None }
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
    game_mode: payload.inventory.game_mode,
    height: payload.world.height,
    saved_at: payload.saved_at,
    block_delta_count: payload.block_deltas.length(),
  })
}
