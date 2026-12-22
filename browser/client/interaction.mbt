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
  player_pos : Array[Double],
  entity_height : Double,
  entity_radius : Double,
) -> Array[String] {
  @level.apply_use_on_action_with_player(
    self.chunk_runtime.chunk_map(),
    self.chunk_runtime.chunk_size,
    action,
    player_pos,
    entity_height,
    entity_radius,
  )
}

///|
fn GameRuntime::mark_interaction_change(
  self : GameRuntime,
  position : Array[Int32],
  keys : Array[String],
) -> Unit {
  if !keys.is_empty() {
    self.chunk_runtime.mark_block_changed(position[0], position[1], position[2])
  }
}

///|
/// Resolve the held item, target and all resulting world changes in one place.
fn GameRuntime::interact(self : GameRuntime, secondary : Bool) -> Unit {
  let inventory = self.player_runtime.inventory_snapshot()
  let selected = inventory.hotbar_slots[inventory.selected_hotbar_index]
  let camera = self.player_camera()
  if !secondary {
    guard self.raycast(camera) is Some(hit) else { return }
    let name = selected.map(slot => slot.name).unwrap_or("")
    let category = selected.map(slot => slot.category).unwrap_or("none")
    let keys = self.apply_use_action(@item.use_item(name, category, hit.block))
    self.mark_interaction_change(hit.block, keys)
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
  guard self.raycast(
      camera,
      include_liquid=@item.item_includes_liquid(item.name, item.category),
    )
    is Some(hit) &&
    !hit.prev.is_null() else {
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
  let player = self.player_runtime.snapshot()
  let keys = self.apply_use_on_action(
    action,
    player.position,
    player.entity_height,
    player.entity_radius,
  )
  // A slab may merge into the hit cell instead of the adjacent placement cell.
  self.mark_interaction_change(hit.block, keys)
  self.mark_interaction_change(previous, keys)
}
