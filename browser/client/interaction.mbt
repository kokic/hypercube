///|
/// Execute every action at the game boundary so nested batches can mix world
/// and player effects. Preserve action order and the returned dirty chunk keys.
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
    Eat(nutrition~, saturation~) => {
      ignore(self.player_runtime.eat(nutrition, saturation))
      []
    }
    BreakBlock(..) =>
      @level.apply_use_action(
        self.chunk_runtime.chunk_map(),
        self.chunk_runtime.chunk_size,
        action,
      )
  }
}

///|
fn GameRuntime::apply_use_on_action(
  self : GameRuntime,
  action : @item.UseOnAction,
  slot : Int32,
) -> Unit {
  let player = self.player_runtime.snapshot()
  let changes = @level.apply_use_on_action(
    self.chunk_runtime.chunk_map(),
    self.chunk_runtime.chunk_size,
    action,
    player_pos=player.position,
    entity_height=player.entity_height,
    entity_radius=player.entity_radius,
  )
  for change in changes {
    let pos = change.position
    self.chunk_runtime.mark_block_changed(pos.x, pos.y, pos.z)
    if change.held_item is Some(item) {
      let held = @player.HotbarSlot::new(item.name, item.category.tag())
      ignore(self.player_runtime.set_hotbar_slot(slot, Some(held)))
    }
  }
}

///|
fn selected_slot(
  inventory : @player.PlayerInventorySnapshot,
) -> @player.HotbarSlot? {
  inventory.hotbar_slots[inventory.selected_hotbar_index]
}

///|
/// Resolve the held item, target and all resulting world changes in one place.
fn GameRuntime::interact(self : GameRuntime, secondary : Bool) -> Unit {
  let inventory = self.player_runtime.inventory_snapshot()
  let selected = selected_slot(inventory)
  let camera = self.player_camera()
  if !secondary {
    guard self.raycast(camera) is Some(hit) else { return }
    let name = selected.map(slot => slot.name).unwrap_or("")
    let category = selected.map(slot => slot.category).unwrap_or("none")
    let keys = self.apply_use_action(@item.use_item(name, category, hit.block))
    if !keys.is_empty() {
      self.chunk_runtime.mark_block_changed(
        hit.block[0],
        hit.block[1],
        hit.block[2],
      )
    }
    return
  }
  guard selected is Some(item) else {
    if self.raycast(camera) is Some(hit) {
      ignore(
        self.mob_runtime.request_zombie_0_navigation(
          self.chunk_runtime.chunk_map(),
          self.chunk_runtime.chunk_size,
          hit.block[0],
          hit.block[1],
          hit.block[2],
        ),
      )
    }
    return
  }
  guard item.category == "item" || item.category == "block" else { return }
  guard self.raycast(camera, held=selected) is Some(hit) && !hit.prev.is_null() else {
    return
  }
  let previous : Array[Int32] = hit.prev.cast_to()
  let action = @item.use_item_on(
    item.name,
    item.category,
    hit.block,
    previous,
    hit.click,
  )
  self.apply_use_on_action(action, inventory.selected_hotbar_index)
}
