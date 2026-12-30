///|
fn GameRuntime::close_inventory(self : GameRuntime) -> Unit {
  self.open_container = None
  ignore(self.player_runtime.set_inventory_open(false))
}

///|
priv enum ContainerAccess {
  Unavailable
  DesignContainer
  Accessible(@player.ContainerInventory)
}

///|
fn GameRuntime::container_access(
  self : GameRuntime,
  inventory : @player.PlayerInventorySnapshot,
  pos : @schema.BlockPos,
) -> ContainerAccess {
  guard inventory.game_mode == "survival" &&
    self.chunk_runtime.container_inventory(pos) is Some(contents) else {
    Unavailable
  }
  // Blueprints preserve blocks, not their contents.
  if self.world.world_type() is @level.WorldType::Design {
    return DesignContainer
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
    Accessible(contents)
  } else {
    Unavailable
  }
}

///|
fn GameRuntime::refresh_inventory_access(
  self : GameRuntime,
) -> @player.ContainerInventory? {
  let inventory = self.player_runtime.inventory_snapshot()
  guard inventory.inventory_open else { None }
  if self.player_runtime.vitals().dead {
    self.close_inventory()
    return None
  }
  guard self.open_container is Some(pos) else { None }
  guard self.container_access(inventory, pos) is Accessible(contents) else {
    self.close_inventory()
    return None
  }
  Some(contents)
}

///|
fn GameRuntime::refuse_container_edit(
  self : GameRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  guard self.chunk_runtime.stored_container(x, y, z) is Some(contents) else {
    false
  }
  let mode = self.player_runtime.inventory_snapshot().game_mode
  self.interaction_hint = if mode == "creative" {
    Some("Switch to Survival to empty the \{contents.kind().name()}")
  } else if contents is Furnace(furnace) && furnace.is_lit() {
    Some("Empty the furnace and let it cool first")
  } else {
    Some("Empty the \{contents.kind().name()} first")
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
    player_pos=Array::from_fixed_array(player.position),
    entity_height=player.entity_height,
    entity_radius=player.entity_radius,
  )
}

///|
fn GameRuntime::spawn_harvest(
  self : GameRuntime,
  pos : @schema.BlockPos,
  drops : ReadOnlyArray[@block.HarvestItem],
) -> Unit {
  for i, item in drops {
    let stack = @player.InventoryStack::new(item.name, item.category, count=item.count)
    let drop = @player.DroppedItem::spawn(stack, pos.x, pos.y, pos.z)
    // Distinct stacks at the same centre would rotate on top of each other.
    let offset = (i.to_double() + 0.5) / drops.length().to_double() - 0.5
    self.dropped_items.push({ ..drop, x: drop.x + offset })
  }
}

///|
fn GameRuntime::apply_use_action(
  self : GameRuntime,
  action : @item.UseAction,
) -> Bool {
  match action {
    Batch(actions) =>
      actions.fold(init=false, (changed, sub) => self.apply_use_action(sub) || changed)
    BreakBlock(pos) => {
      let { x: wx, y: wy, z: wz, } = pos
      let map = self.chunk_runtime.chunk_map()
      let size = self.chunk_runtime.chunk_size
      guard @level.get_block_id(map, size, wx, wy, wz) is Some(id) else { false }
      let survival = self.player_runtime.inventory_snapshot().game_mode == "survival"
      let primary = if survival { @block.harvest(id) } else { None }
      guard (!survival || primary is Some(_)) &&
        !self.refuse_container_edit(wx, wy, wz) else { return false }
      let broken = self.chunk_runtime.break_block(pos, id)
      guard !broken.is_empty() else { return false }
      if primary is Some(drops) {
        self.spawn_harvest(pos, drops)
        for cell in broken {
          guard cell.pos != pos && @block.harvest(cell.id) is Some(extra) else {
            continue
          }
          self.spawn_harvest(cell.pos, extra)
        }
      }
      if self.player_runtime.camp_spawn() == Some(pos) {
        self.player_runtime.set_camp_spawn(None)
        self.interaction_hint = Some("Cot removed. Respawn reset to world spawn")
      }
      self.emit_block_debris(id, wx, wy, wz)
      true
    }
  }
}

///|
fn GameRuntime::change_block(
  self : GameRuntime,
  pos : @schema.BlockPos,
  id : @schema.InternalID,
) -> Bool {
  let { x, y, z } = pos
  let chunk = self.chunk_runtime
  guard @level.get_block_id(chunk.chunk_map(), chunk.chunk_size, x, y, z) is Some(current) &&
    current != id && !self.refuse_container_edit(x, y, z) else { false }
  chunk.set_block(x, y, z, id)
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
    self.change_block(pos, id)
  })
  if action is Sow(_) && changes.is_empty() {
    self.interaction_hint = Some("Sow on open farmland beside water at the same level")
  }
  for i, change in changes {
    let pos = change.position
    let kind : HandActionKind = match change.result {
      Placed(added~, face~) => {
        ignore(self.player_runtime.take_selected())
        self.emit_placement_dust(added, pos, face, merged=added != change.id)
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
  if self.player_runtime.is_boating() {
    if secondary {
      self.player_runtime.pack_skiff()
      self.interaction_hint = Some("Skiff packed. Hold Space to swim")
    }
    return
  }
  if !secondary {
    self.player_runtime.stop_guard()
    if inventory.game_mode == "survival" {
      self.mining = self.survival_primary(inventory, Press)
    } else if self.raycast(self.player_camera()) is Some(hit) {
      self.break_target(hit, inventory)
    }
    return
  }
  self.mining = Released
  let selected = inventory.held_item()
  let rod = selected is Some(item) && item.is_fishing_rod()
  if rod && self.fishing is Some(_) {
    self.reel_in(inventory)
    return
  }
  let target = self.raycast(self.player_camera(), held=selected)
  // A blocked placement must not fall through to activating its support.
  let sneak_place = selected is Some(KnownBlock(_)) && self.player_runtime.is_sneaking()
  if !sneak_place && target is Some(hit) {
    let pos = hit.block
    if inventory.game_mode == "survival" && @block.is_camp_cot(hit.internal_id) {
      if self.world.world_type() is @level.WorldType::Design {
        self.interaction_hint = Some("Blueprints can't set respawn points")
        return
      }
      guard @chunk.can_stream_spawn(pos) &&
        self.player_runtime.camp_landing(self.world, pos) is Some(_) else {
        self.interaction_hint = Some("No safe space to respawn on this cot")
        return
      }
      self.player_runtime.set_camp_spawn(Some(pos))
      let rested = self.world.skip_night()
      self.interaction_hint = if rested {
        Some("Respawn set. Rested until dawn")
      } else {
        Some("Respawn set. Rest at night")
      }
      self.start_hand_action(Tool, inventory)
      return
    }
    match self.container_access(inventory, pos) {
      Accessible(_) => {
        self.open_container = Some(pos)
        ignore(self.player_runtime.set_inventory_open(true))
        return
      }
      DesignContainer => {
        self.interaction_hint = Some("Blueprints can't store container contents")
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
    if @block.pick_berries(hit.internal_id) is Some({ shoot, berries }) {
      guard self.change_block(pos, shoot) else { return }
      if inventory.game_mode == "survival" {
        let stack = @player.InventoryStack::new(berries.name, berries.category)
        self.spawn_drop(stack, pos.x, pos.y, pos.z)
      }
      self.start_hand_action(Tool, inventory)
      return
    }
  }
  if self.player_runtime.start_guard() {
    self.hand_action = None
    return
  }
  if self.player_runtime.launch_skiff(target) is Some(result) {
    self.interaction_hint = Some(match result {
      Boarded => {
        self.hand_action = None
        "WASD to paddle. Right-click to pack"
      }
      InFlight => "Double-tap Space to stop flying first"
      NoLaunchSite => "Aim at a nearby open water surface"
    })
    return
  }
  if rod {
    self.cast_line(inventory, target)
    return
  }
  if selected is Some(item) && item.is_camp_compass() {
    self.interaction_hint = Some(self.compass_hint())
    return
  }
  if self.player_runtime.try_eat_selected() {
    self.start_hand_action(Eat, inventory)
    return
  }
  guard target is Some(hit) else { return }
  let action = @item.use_item_on(selected, hit.block, hit.face, hit.click)
  self.apply_use_on_action(action, hit, inventory)
}
