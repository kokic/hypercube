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
      if @level.get_block_id(map, size, wx, wy + 1, wz) is Some(above) &&
        @block.lookup_by_internal_id(above) is Some(plant) &&
        plant.shape is Plant(_) && plant.can_place_on(id, PosY) {
        let detached = self.chunk_runtime.set_block(wx, wy + 1, wz, @schema.AIR_ID)
        if detached &&
          drop is Some(_) &&
          @block.harvest(above) is Some((item, count)) {
          let stack = @player.InventoryStack::new(item.name, item.category, count~)
          self.spawn_drop(stack, wx, wy + 1, wz)
        }
      }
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
        ignore(self.player_runtime.take_selected())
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
      Picked(item) => {
        if inventory.game_mode == "survival" {
          let stack = @player.InventoryStack::new(item.name, item.category)
          self.spawn_drop(stack, pos.x, pos.y, pos.z)
        }
        Tool
      }
    }
    if i == 0 {
      self.start_hand_action(kind, inventory)
    }
  }
}

///|
fn GameRuntime::break_target(
  self : GameRuntime,
  hit : @level.RaycastResult,
  inventory : @player.PlayerInventorySnapshot,
) -> Unit {
  let action = @item.use_item(inventory.held_item(), hit.block)
  guard !self.apply_use_action(action).is_empty() else { return }
  if inventory.game_mode == "creative" {
    self.start_hand_action(Strike, inventory)
  }
  self.chunk_runtime.mark_block_changed(
    hit.block[0],
    hit.block[1],
    hit.block[2],
  )
}

///|
fn GameRuntime::interact(self : GameRuntime, secondary : Bool) -> Unit {
  let inventory = self.player_runtime.inventory_snapshot()
  guard !self.player_runtime.vitals().dead &&
    !inventory.inventory_open &&
    inventory.game_mode != "spectator" else {
    return
  }
  if !secondary {
    if inventory.game_mode == "survival" {
      self.mining = self.mine_target(inventory, None, 0.0)
    } else if self.raycast(self.player_camera()) is Some(hit) {
      self.break_target(hit, inventory)
    }
    return
  }
  self.mining = Released
  if self.player_runtime.try_eat_selected() {
    self.start_hand_action(Eat, inventory)
    return
  }
  let selected = inventory.held_item()
  guard self.raycast(self.player_camera(), held=selected) is Some(hit) &&
    !hit.prev.is_null() else {
    return
  }
  let previous : Array[Int32] = hit.prev.cast_to()
  let action = @item.use_item_on(selected, hit.block, previous, hit.click)
  self.apply_use_on_action(action, hit, inventory)
}
