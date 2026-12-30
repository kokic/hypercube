///|
pub fn PlayerRuntime::inventory_snapshot(
  self : PlayerRuntime,
) -> PlayerInventorySnapshot {
  self.inventory.snapshot()
}

///|
pub fn PlayerRuntime::set_game_mode(
  self : PlayerRuntime,
  mode : String,
) -> PlayerInventorySnapshot {
  let previous = self.inventory.snapshot.game_mode
  let snapshot = self.inventory.set_game_mode(mode)
  if snapshot.game_mode != previous {
    self.held_use = Inactive
  }
  self.apply_mode(snapshot.game_mode)
  snapshot
}

///|
fn PlayerRuntime::apply_mode(self : PlayerRuntime, mode : String) -> Unit {
  if !in_survival_mode(mode) {
    self.fall_start_y = None
  }
  if mode != "creative" {
    self.flying = false
  }
}

///|
/// Toggle creative flight. Has no effect outside creative mode.
pub fn PlayerRuntime::toggle_flight(self : PlayerRuntime) -> PlayerSnapshot {
  guard self.inventory.snapshot().game_mode == "creative" else {
    return self.snapshot()
  }
  self.held_use = Inactive
  self.flying = !self.flying
  self.velocity_y = 0.0
  self.fall_start_y = None
  self.snapshot()
}

///|
pub fn PlayerRuntime::select_hotbar(
  self : PlayerRuntime,
  index : HotbarIndex,
) -> Bool {
  let snapshot = self.inventory.snapshot
  guard index.value != snapshot.selected_hotbar_index.value else { false }
  self.held_use = Inactive
  self.inventory.snapshot = { ..snapshot, selected_hotbar_index: index, }
  true
}

///|
fn PlayerRuntime::set_hotbar_slot(
  self : PlayerRuntime,
  index : HotbarIndex,
  slot : InventoryStack?,
) -> Unit {
  let snapshot = self.inventory.snapshot
  if index.value == snapshot.selected_hotbar_index.value {
    self.held_use = Inactive
  }
  let slots = snapshot.slots.copy()
  slots[index.value] = slot
  self.inventory.snapshot = { ..snapshot, slots, }
}

///|
pub fn PlayerRuntime::set_creative_slot(
  self : PlayerRuntime,
  index : HotbarIndex,
  stack : InventoryStack,
) -> Unit {
  guard self.inventory.snapshot.game_mode == "creative" &&
    !self.vitals.dead else { return }
  self.set_hotbar_slot(index, Some(stack))
}

///|
pub fn PlayerRuntime::replace_selected(
  self : PlayerRuntime,
  stack : InventoryStack,
) -> Unit {
  let selected = self.inventory.snapshot.selected_hotbar_index
  self.set_hotbar_slot(selected, Some(stack))
}

///|
pub(all) enum StorageAction {
  Primary
  Secondary
  TakeOne
}

///|
pub fn PlayerRuntime::interact_storage(
  self : PlayerRuntime,
  index : StorageIndex,
  action : StorageAction,
) -> Unit {
  let snapshot = self.inventory.snapshot
  guard self.storage_transfer(snapshot.slots[index.value], action, ReadWrite)
    is Some(change) else {
    return
  }
  self.commit_storage_transfer(index, snapshot.selected_hotbar_index, change)
}

///|
pub fn PlayerRuntime::swap_storage(
  self : PlayerRuntime,
  index : StorageIndex,
  hotbar : HotbarIndex,
) -> Unit {
  guard self.can_access_storage() else { return }
  self.exchange_slots(index, hotbar)
}

///|
pub fn PlayerRuntime::pick_block(self : PlayerRuntime, id : @schema.InternalID) -> Bool {
  let inventory = self.inventory.snapshot
  let creative = inventory.game_mode == "creative"
  guard (creative || in_survival_mode(inventory.game_mode)) &&
    !inventory.inventory_open && !self.vitals.dead && !self.is_boating() &&
    @block.placement_material(id) is Some(material) else { false }
  if inventory.selected_slot() is Some(held) && held.matches_target(material) {
    return false
  }
  // Creative shares the hotbar but must not pull from survival storage.
  let limit = if creative { HOTBAR_SLOT_COUNT } else { inventory.slots.length() }
  for i, slot in inventory.slots[:limit] {
    guard slot is Some(stack) && stack.matches_target(material) else { continue }
    if i < HOTBAR_SLOT_COUNT {
      return self.select_hotbar({ value: i })
    }
    self.release_secondary()
    self.exchange_slots({ value: i }, inventory.selected_hotbar_index)
    return true
  }
  guard creative else { false }
  self.set_creative_slot(inventory.selected_hotbar_index, { target: material, count: 1 })
  true
}

///|
fn PlayerRuntime::exchange_slots(
  self : PlayerRuntime,
  index : StorageIndex,
  hotbar : HotbarIndex,
) -> Unit {
  let slots = self.inventory.snapshot.slots
  self.commit_storage_transfer(index, hotbar, {
    held: slots[index.value],
    stored: slots[hotbar.value],
  })
}

///|
fn PlayerRuntime::commit_storage_transfer(
  self : PlayerRuntime,
  index : StorageIndex,
  hotbar : HotbarIndex,
  change : StorageTransfer,
) -> Unit {
  let snapshot = self.inventory.snapshot
  let slots = snapshot.slots.copy()
  slots[hotbar.value] = change.held
  slots[index.value] = change.stored
  self.inventory.snapshot = { ..snapshot, slots, }
}

///|
priv enum StorageAccess {
  ReadWrite
  TakeOnly
}

///|
priv struct StorageTransfer {
  held : InventoryStack?
  stored : InventoryStack?
}

///|
fn PlayerRuntime::can_access_storage(self : PlayerRuntime) -> Bool {
  let snapshot = self.inventory.snapshot
  snapshot.inventory_open && in_survival_mode(snapshot.game_mode) && !self.vitals.dead
}

///|
fn PlayerRuntime::storage_transfer(
  self : PlayerRuntime,
  stored : InventoryStack?,
  action : StorageAction,
  access : StorageAccess,
) -> StorageTransfer? {
  guard self.can_access_storage() else { None }
  let held = self.inventory.snapshot.selected_slot()
  let taking = access is TakeOnly || action is TakeOne || held is None
  let from = if taking { stored } else { held }
  let to = if taking { held } else { stored }
  guard from is Some(source) else { None }
  if to is Some(target) && !source.same_item(target) {
    guard access is ReadWrite && action is Primary else { return None }
    return Some({ held: stored, stored: held, })
  }
  let count = to.map_or(0, stack => stack.count)
  let requested = match action {
    Primary => source.count
    Secondary if taking => (source.count + 1) / 2
    Secondary | TakeOne => 1
  }
  let moved = requested.min(source.stack_limit() - count)
  guard moved > 0 else { None }
  let received = Some({ ..source, count: count + moved, })
  let remaining = if moved == source.count {
    None
  } else {
    Some({ ..source, count: source.count - moved, })
  }
  if taking {
    Some({ held: received, stored: remaining, })
  } else {
    Some({ held: remaining, stored: received, })
  }
}

///|
pub fn PlayerRuntime::set_inventory_open(
  self : PlayerRuntime,
  open : Bool,
) -> PlayerInventorySnapshot {
  // Opening the panel takes away swimming input. Never pack the skiff under it.
  guard !open || !self.is_boating() else { return self.inventory.snapshot }
  if open {
    self.release_secondary()
  }
  self.inventory.set_inventory_open(open)
}
