///|
/// JavaScript numbers are not necessarily integer slot indices.
fn slot_index(value : Double) -> Int32? {
  let index = value.to_int()
  guard index.to_double() == value else { None }
  Some(index)
}

///|
fn storage_action(tag : String) -> @player.StorageAction? {
  match tag {
    "primary" => Some(@player.StorageAction::Primary)
    "secondary" => Some(@player.StorageAction::Secondary)
    "take-one" => Some(@player.StorageAction::TakeOne)
    _ => None
  }
}

///|
fn GameRuntime::pick_block(self : GameRuntime) -> InventoryView? {
  guard !(self.world.world_type() is @level.WorldType::Design) else { None }
  let inventory = self.player_runtime.inventory_snapshot()
  let eye = self.player_camera()
  guard self.aimed_block(eye, inventory, self.current_mining(eye))
    is Hit(hit) else { None }
  self.pick(WorldBlock(hit.internal_id))
}

///|
fn GameRuntime::pick(self : GameRuntime, source : @player.PickSource) -> InventoryView? {
  match self.player_runtime.pick(source) {
    Unchanged => None
    InventoryFull => {
      self.interaction_hint = Some("Inventory full")
      None
    }
    Picked => {
      self.mining = Released
      self.fishing = None
      self.hand_action = None
      Some(self.inventory_view())
    }
  }
}

///|
/// Player input, hotbar, and inventory state.
fn register_player_api(game : GameRuntime) -> Unit {
  let designer = game.world.world_type() is @level.WorldType::Design
  @ffi.cast_global_set("mcCollectInventoryItems", () => inventory_items)
  @ffi.cast_global_set("mcHotbarSlotCount", @player.HOTBAR_SLOT_COUNT)
  @ffi.cast_global_set("mcPlayerSnapshot", () => game.player_runtime.snapshot())
  @ffi.cast_global_set("mcSetPlayerMoveIntent", (input : @player.MoveInput) => {
    game.player_runtime.set_move_intent(input)
  })
  @ffi.cast_global_set("mcAddPlayerLookIntent", (yaw : Double, pitch : Double) => {
    game.player_runtime.add_look_intent(yaw, pitch)
  })
  @ffi.cast_global_set("mcPlayerInventorySnapshot", () => game.inventory_view())
  @ffi.cast_global_set("mcSetPlayerGameMode", (mode : String) => {
    let inventory = game.player_runtime.set_game_mode(mode)
    if inventory.game_mode != "survival" {
      game.fishing = None
    }
    let contents = game.refresh_inventory_access()
    game.inventory_view(contents~)
  })
  @ffi.cast_global_set("mcTogglePerspective", () => game.toggle_perspective())
  @ffi.cast_global_set("mcTogglePlayerFlight", () => {
    ignore(game.player_runtime.toggle_flight())
  })
  @ffi.cast_global_set("mcPickBlock", () => game.pick_block())
  @ffi.cast_global_set("mcSelectPlayerHotbar", (value : Double) => {
    if !(game.inventory_panel is FieldMap(_)) &&
      slot_index(value).bind(@player.HotbarIndex::parse) is Some(index) &&
      game.player_runtime.select_hotbar(index) {
      game.mining = Released
      game.fishing = None
    }
    game.inventory_view()
  })
  @ffi.cast_global_set("mcInteractPlayerStorage", (value : Double, tag : String) => {
    if !(game.inventory_panel is FieldMap(_)) &&
      (!designer || game.player_runtime.inventory_snapshot().game_mode == "survival") &&
      slot_index(value).bind(@player.StorageIndex::parse) is Some(index) &&
      storage_action(tag) is Some(action) {
      game.player_runtime.interact_storage(index, action)
    }
    game.inventory_view()
  })
  @ffi.cast_global_set("mcSwapPlayerStorage", (source : Double, target : Double) => {
    if game.in_backpack() &&
      slot_index(source).bind(@player.StorageIndex::parse) is Some(index) &&
      slot_index(target).bind(@player.HotbarIndex::parse) is Some(hotbar) {
      game.player_runtime.swap_storage(index, hotbar)
    }
    game.inventory_view()
  })
  @ffi.cast_global_set("mcSetBeltLantern", (value : @ffi.JsValue) => {
    let equip = value == @ffi.JsValue::cast_from(true)
    if game.in_backpack() && (equip || value == @ffi.JsValue::cast_from(false)) {
      game.player_runtime.set_belt_lantern(equip)
    }
    game.inventory_view()
  })
  @ffi.cast_global_set("mcInteractContainer", (value : Double, tag : String) => {
    if game.refresh_inventory_access() is Some(contents) &&
      slot_index(value) is Some(index) &&
      storage_action(tag) is Some(action) &&
      game.player_runtime.interact_container(contents, index, action) is Some(updated) {
      game.chunk_runtime.store_container(updated)
    }
    game.inventory_view()
  })
  @ffi.cast_global_set("mcTransferBarrelStack", (source : String, value : Double) => {
    if game.refresh_inventory_access() is Some(Barrel(barrel)) &&
      slot_index(value) is Some(index) &&
      @player.BarrelTransferSource::parse(source, index) is Some(slot) &&
      game.player_runtime.transfer_barrel_stack(barrel, slot) is Some(updated) {
      game.chunk_runtime.store_container(Barrel(updated))
    }
    game.inventory_view()
  })
  @ffi.cast_global_set("mcPickCreativeItem", (name : String, category : String) => {
    guard game.inventory_panel is Backpack &&
      @item.Category::from_tag(category) is Some(kind) &&
      @player.InventoryStack::parse(name, kind) is Some(stack) else { None }
    game.pick(CreativeCatalog(stack.target))
  })
  @ffi.cast_global_set("mcOpenFieldMap", () => {
    let inventory = game.player_runtime.inventory_snapshot()
    guard !designer && game.can_interact(inventory) && inventory.carries_field_map() else {
      return None
    }
    game.open_field_map()
    Some(game.inventory_view())
  })
  @ffi.cast_global_set("mcSetPlayerInventoryOpen", (open : Bool) => {
    if !open {
      game.close_inventory()
    } else if game.can_interact(game.player_runtime.inventory_snapshot()) {
      game.open_inventory(Backpack)
    }
    game.inventory_view()
  })
}
