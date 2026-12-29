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
      let inventory = self.player_runtime.inventory
      let snapshot = inventory.snapshot()
      let harvest = if snapshot.game_mode == "survival" {
        guard snapshot.with_harvest(id) is Some(next) else { return [] }
        Some(next)
      } else {
        None
      }
      let keys = @level.apply_use_action(map, size, action)
      guard !keys.is_empty() else { [] }
      if harvest is Some(next) {
        ignore(inventory.restore(next))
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
  slot : Int32,
) -> Unit {
  let player = self.player_runtime.snapshot()
  let changes = @level.apply_use_on_action(
    self.chunk_runtime.chunk_map(),
    self.chunk_runtime.chunk_size,
    action,
    player_pos=Array::from_fixed_array(player.position),
    entity_height=player.entity_height,
    entity_radius=player.entity_radius,
  )
  for change in changes {
    let pos = change.position
    self.chunk_runtime.mark_block_changed(pos.x, pos.y, pos.z)
    match change.result {
      Placed(added~, face~) => {
        ignore(self.player_runtime.consume_selected())
        self.emit_placement_dust(
          added,
          pos,
          face.normal(),
          merged=added != change.id,
        )
      }
      Replaced(held_item=Some(item)) => {
        let held = @player.HotbarSlot::new(item.name, item.category.tag())
        ignore(self.player_runtime.set_hotbar_slot(slot, Some(held)))
        self.emit_bucket_particles(change, hit)
      }
      Replaced(held_item=None) => ()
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
  guard !self.player_runtime.vitals().dead && inventory.game_mode != "spectator" else {
    return
  }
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
  if self.player_runtime.try_eat_selected() {
    return
  }
  guard self.raycast(camera, held=selected) is Some(hit) && !hit.prev.is_null() else {
    return
  }
  let previous : Array[Int32] = hit.prev.cast_to()
  let action = @item.use_item_on(
    selected.map(slot => slot.name).unwrap_or(""),
    selected.map(slot => slot.category).unwrap_or("none"),
    hit.block,
    previous,
    hit.click,
  )
  self.apply_use_on_action(action, hit, inventory.selected_hotbar_index)
}
