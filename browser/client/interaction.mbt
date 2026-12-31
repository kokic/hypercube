///|
priv enum InventoryPanel {
  Backpack
  Container(@schema.BlockPos)
  FieldMap(FieldMapView)
}

///|
fn GameRuntime::in_backpack(self : GameRuntime) -> Bool {
  self.player_runtime.inventory_snapshot().inventory_open &&
  self.inventory_panel is Backpack && !(self.world.world_type() is Design)
}

///|
fn GameRuntime::open_inventory(self : GameRuntime, panel : InventoryPanel) -> Unit {
  // Editable storage could displace the skiff while swimming input is disabled.
  guard panel is FieldMap(_) || !self.player_runtime.is_boating() else {
    self.interaction_hint = Some("Right-click to pack the skiff first")
    return
  }
  self.player_runtime.set_inventory_open(true)
  self.inventory_panel = panel
  self.mining = Released
  self.fishing = None
}

///|
fn GameRuntime::close_inventory(self : GameRuntime) -> Unit {
  self.inventory_panel = Backpack
  self.player_runtime.set_inventory_open(false)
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
  if self.player_runtime.vitals().dead || inventory.game_mode == "spectator" {
    self.close_inventory()
    return None
  }
  guard self.inventory_panel is Container(pos) else { None }
  guard self.can_target(self.player_eye(), pos) &&
    self.container_access(inventory, pos) is Accessible(contents) else {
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
      self.sound_contact(id, Fracture)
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
  // An empty section needs no mesh. Replacing liquid or merging a slab
  // next to the hit face, however, edits a second existing block.
  guard @level.get_block_id(chunk.chunk_map(), chunk.chunk_size, x, y, z) is Some(current) &&
    current != id && (current == @schema.AIR_ID || chunk.has_rendered_section(x, y, z)) &&
    !self.refuse_container_edit(x, y, z) else { false }
  chunk.set_block(x, y, z, id)
}

///|
fn GameRuntime::apply_use_on_action(
  self : GameRuntime,
  action : @item.UseOnAction,
  hit : @level.RaycastResult,
  inventory : @player.PlayerInventorySnapshot,
) -> Unit {
  let interaction = self.player_runtime.interaction(self.world)
  let changes = interaction.apply_use_on_action(action, (pos, id) => {
    guard self.in_render_range(self.player_eye(), pos) else { return false }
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
        self.player_runtime.consume_placement(action)
        self.sound_contact(added, Place)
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
priv enum SupportAction {
  Rest
  OpenContainer
  RefuseStorage
  ToggleDoor(@block.DoorPair)
  TogglePanel(@block.PanelToggle)
  Pick(@block.BerryPick)
}

///|
/// A hold observes the same priority as a press, but cannot activate a support.
fn GameRuntime::support_action(
  self : GameRuntime,
  inventory : @player.PlayerInventorySnapshot,
  hit : @level.RaycastResult,
) -> SupportAction? {
  if inventory.held_item() is Some(KnownBlock(_)) && self.player_runtime.is_sneaking() {
    return None
  }
  let id = hit.internal_id
  if inventory.game_mode == "survival" && @block.is_camp_cot(id) {
    return Some(Rest)
  }
  match self.container_access(inventory, hit.block) {
    Accessible(_) => return Some(OpenContainer)
    DesignContainer => return Some(RefuseStorage)
    Unavailable => ()
  }
  if @block.door_pair(id) is Some(door) {
    return Some(ToggleDoor(door))
  }
  if @block.panel_toggle(id) is Some(panel) {
    return Some(TogglePanel(panel))
  }
  @block.pick_berries(id).map(pick => Pick(pick))
}

///|
fn GameRuntime::activate_support(
  self : GameRuntime,
  action : SupportAction,
  pos : @schema.BlockPos,
  inventory : @player.PlayerInventorySnapshot,
) -> Unit {
  match action {
    Rest => {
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
    }
    OpenContainer => {
      self.open_inventory(Container(pos))
      return
    }
    RefuseStorage => {
      self.interaction_hint = Some("Blueprints can't store container contents")
      return
    }
    ToggleDoor(door) => {
      let actor = self.player_runtime.interaction(self.world)
      guard self.chunk_runtime.edit_door(pos, door, Toggle(actor)) else {
        return
      }
    }
    TogglePanel(toggle) => {
      let actor = self.player_runtime.interaction(self.world)
      guard self.chunk_runtime.toggle_panel(pos, toggle, actor) else {
        self.interaction_hint = Some("The panel is blocked")
        return
      }
      self.sounds.push(latch_sound)
    }
    Pick({ shoot, berries }) => {
      guard self.change_block(pos, shoot) else { return }
      if inventory.game_mode == "survival" {
        let stack = @player.InventoryStack::new(berries.name, berries.category)
        self.spawn_drop(stack, pos.x, pos.y, pos.z)
      }
    }
  }
  self.start_hand_action(Tool, inventory)
}

///|
fn GameRuntime::advance_placement(self : GameRuntime, delta : Double) -> Unit {
  guard self.player_runtime.repeat_placement(delta) is Some(name) else { return }
  let held = Some(@item.UseTarget::KnownBlock(name))
  guard self.aim(self.player_camera(), held~) is Hit(hit) else { return }
  let inventory = self.player_runtime.inventory_snapshot()
  if self.support_action(inventory, hit) is Some(_) {
    self.player_runtime.release_secondary()
    return
  }
  let action = @item.use_item_on(held, hit.block, hit.face, hit.click)
  self.apply_use_on_action(action, hit, inventory)
}

///|
fn GameRuntime::can_interact(
  self : GameRuntime,
  inventory : @player.PlayerInventorySnapshot,
) -> Bool {
  !self.player_runtime.vitals().dead && !inventory.inventory_open &&
  inventory.game_mode != "spectator"
}

///|
fn GameRuntime::open_field_map(self : GameRuntime) -> Unit {
  self.open_inventory(FieldMap(self.field_map()))
}

///|
fn GameRuntime::interact(self : GameRuntime, secondary : Bool) -> Unit {
  self.player_runtime.release_secondary()
  let inventory = self.player_runtime.inventory_snapshot()
  guard self.can_interact(inventory) else { return }
  if self.player_runtime.is_boating() {
    if secondary {
      self.player_runtime.pack_skiff()
      self.interaction_hint = Some("Skiff packed. Hold Space to swim")
    }
    return
  }
  if !secondary {
    if inventory.game_mode == "survival" {
      self.mining = self.survival_primary(inventory, Press)
    } else if self.aim(self.player_camera()) is Hit(hit) {
      self.break_target(hit, inventory)
    }
    return
  }
  self.mining = Released
  self.player_runtime.apply_look_intent()
  let selected = inventory.held_item()
  let rod = selected is Some(item) && item.is_fishing_rod()
  if rod && self.fishing is Some(_) {
    self.reel_in(inventory)
    return
  }
  let target = self.aim(self.player_camera(), held=selected).hit()
  if target is Some(hit) && self.support_action(inventory, hit) is Some(action) {
    self.activate_support(action, hit.block, inventory)
    return
  }
  if selected is Some(item) && item.is_field_map() {
    self.open_field_map()
    return
  }
  if self.player_runtime.draw_bow() is Some(draw) {
    match draw {
      Started => self.hand_action = None
      NoArrows => self.interaction_hint = Some("Out of arrows")
    }
    return
  }
  if self.player_runtime.start_guard() {
    self.hand_action = None
    return
  }
  if self.player_runtime.launch_skiff(target) is Some(result) {
    self.interaction_hint = Some(match result {
      Boarded => {
        self.hand_action = None
        if !(self.world.world_type() is Design) && inventory.carries_field_map() {
          "WASD to paddle. M for map. Right-click to pack"
        } else {
          "WASD to paddle. Right-click to pack"
        }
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
