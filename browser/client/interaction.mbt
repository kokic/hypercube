///|
fn GameRuntime::close_inventory(self : GameRuntime) -> Unit {
  self.open_barrel = None
  ignore(self.player_runtime.set_inventory_open(false))
}

///|
priv enum BarrelAccess {
  Unavailable
  DesignBarrel
  Accessible(@player.BarrelInventory)
}

///|
fn GameRuntime::barrel_access(
  self : GameRuntime,
  inventory : @player.PlayerInventorySnapshot,
  pos : @schema.BlockPos,
) -> BarrelAccess {
  guard inventory.game_mode == "survival" &&
    self.chunk_runtime.barrel_inventory(pos) is Some(barrel) else {
    Unavailable
  }
  // Blueprints preserve blocks, not their contents.
  if self.world.world_type() is @level.WorldType::Design {
    return DesignBarrel
  }
  // Gravity can carry the player out of reach while the panel owns input.
  let eye = self.player_eye()
  fn gap(axis : Int32, coordinate : Int32) -> Double {
    let min = coordinate.to_double()
    eye[axis] - eye[axis].clamp(min~, max=min + 1.0)
  }
  let dx = gap(0, pos.x)
  let dy = gap(1, pos.y)
  let dz = gap(2, pos.z)
  if dx * dx + dy * dy + dz * dz <= INTERACTION_DISTANCE * INTERACTION_DISTANCE {
    Accessible(barrel)
  } else {
    Unavailable
  }
}

///|
fn GameRuntime::refresh_inventory_access(
  self : GameRuntime,
) -> @player.BarrelInventory? {
  let inventory = self.player_runtime.inventory_snapshot()
  guard inventory.inventory_open else { None }
  if self.player_runtime.vitals().dead {
    self.close_inventory()
    return None
  }
  guard self.open_barrel is Some(pos) else { None }
  guard self.barrel_access(inventory, pos) is Accessible(barrel) else {
    self.close_inventory()
    return None
  }
  Some(barrel)
}

///|
fn GameRuntime::refuse_barrel_edit(
  self : GameRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  guard self.chunk_runtime.has_barrel_items(x, y, z) else { false }
  let mode = self.player_runtime.inventory_snapshot().game_mode
  self.interaction_hint = if mode == "creative" {
    Some("Switch to Survival to empty the barrel")
  } else {
    Some("Empty the barrel first")
  }
  true
}

///|
fn GameRuntime::player_interaction(self : GameRuntime) -> @level.BlockInteraction {
  let player = self.player_runtime.snapshot()
  @level.BlockInteraction::new(
    self.world,
    self.chunk_runtime.chunk_map(),
    self.chunk_runtime.chunk_size,
    (x, y, z) => self.refuse_barrel_edit(x, y, z),
    player_pos=Array::from_fixed_array(player.position),
    entity_height=player.entity_height,
    entity_radius=player.entity_radius,
  )
}

///|
fn GameRuntime::apply_use_action(
  self : GameRuntime,
  action : @item.UseAction,
) -> Bool {
  match action {
    None => false
    Batch(actions) =>
      actions.fold(init=false, (changed, sub) => self.apply_use_action(sub) || changed)
    BreakBlock(wx~, wy~, wz~) => {
      let map = self.chunk_runtime.chunk_map()
      let size = self.chunk_runtime.chunk_size
      guard @level.get_block_id(map, size, wx, wy, wz) is Some(id) else { false }
      let drop = if self.player_runtime.inventory_snapshot().game_mode == "survival" {
        guard @block.harvest(id) is Some((item, count)) else { return false }
        Some(@player.InventoryStack::new(item.name, item.category, count~))
      } else {
        None
      }
      let above = @level.get_block_id(map, size, wx, wy + 1, wz)
      if @block.door_pair(id) is Some(door) {
        let pos = @schema.BlockPos(wx, wy, wz)
        guard self.chunk_runtime.edit_door(pos, door, Remove) else { return false }
      } else if above.bind(@block.door_pair) is Some(door) && !door.is_upper {
        let pos = @schema.BlockPos(wx, wy + 1, wz)
        guard !self.refuse_barrel_edit(wx, wy, wz) &&
          self.chunk_runtime.edit_door(pos, door, RemoveWithSupport) else {
          return false
        }
        if drop is Some(_) && @block.harvest(door.lower) is Some((item, count)) {
          let stack = @player.InventoryStack::new(item.name, item.category, count~)
          self.spawn_drop(stack, wx, wy + 1, wz)
        }
      } else {
        guard !self.player_interaction().apply_use_action(action).is_empty() else {
          return false
        }
        self.chunk_runtime.mark_block_changed(wx, wy, wz)
      }
      if drop is Some(stack) {
        self.spawn_drop(stack, wx, wy, wz)
      }
      self.emit_block_debris(id, wx, wy, wz)
      if above is Some(above) &&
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
      true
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
  let interaction = self.player_interaction()
  let changes = interaction.apply_use_on_action(action, (pos, id) => {
    if @block.door_pair(id) is Some(door) {
      return self.chunk_runtime.edit_door(pos, door, Install(interaction))
    }
    guard interaction.set_block_id(pos.x, pos.y, pos.z, id) is Some(keys) &&
      !keys.is_empty() else { false }
    self.chunk_runtime.mark_block_changed(pos.x, pos.y, pos.z)
    true
  })
  for i, change in changes {
    let pos = change.position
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
  guard self.apply_use_action(action) else { return }
  if inventory.game_mode == "creative" {
    self.start_hand_action(Strike, inventory)
  }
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
  let selected = inventory.held_item()
  let target = self.raycast(self.player_camera(), held=selected)
  if target is Some(hit) {
    let pos = @schema.BlockPos(hit.block[0], hit.block[1], hit.block[2])
    match self.barrel_access(inventory, pos) {
      Accessible(barrel) => {
        self.open_barrel = Some(barrel.pos)
        ignore(self.player_runtime.set_inventory_open(true))
        return
      }
      DesignBarrel => {
        self.interaction_hint = Some("Blueprints can't store barrel contents")
        return
      }
      Unavailable => ()
    }
    if @block.door_pair(hit.internal_id) is Some(door) {
      if self.chunk_runtime.edit_door(pos, door, Toggle(self.player_interaction())) {
        self.start_hand_action(Tool, inventory)
      }
      return
    }
    if @block.toggled_fence_gate(hit.internal_id) is Some(id) {
      guard self.player_interaction().fits(id, pos.x, pos.y, pos.z) else {
        return
      }
      if self.chunk_runtime.set_block(pos.x, pos.y, pos.z, id) {
        self.start_hand_action(Tool, inventory)
      }
      return
    }
  }
  if self.player_runtime.try_eat_selected() {
    self.start_hand_action(Eat, inventory)
    return
  }
  guard target is Some(hit) && !hit.prev.is_null() else {
    return
  }
  let previous : Array[Int32] = hit.prev.cast_to()
  let action = @item.use_item_on(selected, hit.block, previous, hit.click)
  self.apply_use_on_action(action, hit, inventory)
}
