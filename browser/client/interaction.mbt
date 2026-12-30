///|
fn GameRuntime::apply_use_action(
  self : GameRuntime,
  action : @item.UseAction,
) -> Array[String] {
  match action {
    None => []
    Batch(actions) => {
      let dirty_chunks : Array[String] = []
      for action in actions {
        for key in self.apply_use_action(action) {
          dirty_chunks.push(key)
        }
      }
      dirty_chunks
    }
    BreakBlock(wx~, wy~, wz~) => {
      let map = self.chunk_runtime.chunk_map()
      let size = self.chunk_runtime.chunk_size
      guard @level.get_block_id(map, size, wx, wy, wz) is Some(id) else { [] }
      let drop = if self.player_runtime.inventory_snapshot().game_mode == "survival" {
        guard @block.harvest(id) is Some((item, count)) else { return [] }
        Some(@player.InventoryStack::new(item.name, item.category, count~))
      } else {
        None
      }
      let keys = @level.apply_use_action(
        self.chunk_runtime.world, map, size, action,
      )
      guard !keys.is_empty() else { [] }
      if drop is Some(stack) {
        self.spawn_drop(stack, wx, wy, wz)
      }
      self.emit_block_debris(id, wx, wy, wz)
      keys
    }
  }
}

///|
fn GameRuntime::apply_use_on_action(
  self : GameRuntime,
  action : @item.UseOnAction,
  hit : @level.RaycastResult,
  inventory : @player.PlayerInventorySnapshot,
) -> Unit {
  let player = self.player_runtime.snapshot()
  let changes = @level.apply_use_on_action(
    self.chunk_runtime.world,
    self.chunk_runtime.chunk_map(),
    self.chunk_runtime.chunk_size,
    action,
    player_pos=Array::from_fixed_array(player.position),
    entity_height=player.entity_height,
    entity_radius=player.entity_radius,
  )
  for i, change in changes {
    let pos = change.position
    self.chunk_runtime.mark_block_changed(pos.x, pos.y, pos.z)
    let kind : HandActionKind = match change.result {
      Placed(added~, face~) => {
        ignore(self.player_runtime.consume_selected())
        self.emit_placement_dust(
          added,
          pos,
          face.normal(),
          merged=added != change.id,
        )
        Place
      }
      Replaced(held_item=Some(item)) => {
        let held = @player.InventoryStack::new(item.name, item.category)
        self.player_runtime.replace_selected(held)
        self.emit_bucket_particles(change, hit)
        Bucket
      }
      Replaced(held_item=None) => Tool
    }
    if i == 0 {
      self.start_hand_action(kind, inventory)
    }
  }
}

///|
/// Resolve the held item, target and all resulting world changes in one place.
fn GameRuntime::interact(self : GameRuntime, secondary : Bool) -> Unit {
  let inventory = self.player_runtime.inventory_snapshot()
  guard !self.player_runtime.vitals().dead && inventory.game_mode != "spectator" else {
    return
  }
  let selected = inventory.held_item()
  let camera = self.player_camera()
  if !secondary {
    guard self.raycast(camera) is Some(hit) else { return }
    let keys = self.apply_use_action(@item.use_item(selected, hit.block))
    if !keys.is_empty() {
      self.start_hand_action(Strike, inventory)
      self.chunk_runtime.mark_block_changed(
        hit.block[0],
        hit.block[1],
        hit.block[2],
      )
    }
    return
  }
  if self.player_runtime.try_eat_selected() {
    self.start_hand_action(Eat, inventory)
    return
  }
  guard self.raycast(camera, held=selected) is Some(hit) && !hit.prev.is_null() else {
    return
  }
  let previous : Array[Int32] = hit.prev.cast_to()
  let action = @item.use_item_on(selected, hit.block, previous, hit.click)
  self.apply_use_on_action(action, hit, inventory)
}
