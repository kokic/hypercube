///|
pub fn PlayerRuntime::inventory_snapshot(
  self : PlayerRuntime,
) -> PlayerInventorySnapshot {
  self.inventory.snapshot()
}

///|
pub fn PlayerRuntime::restore_inventory(
  self : PlayerRuntime,
  snapshot : PlayerInventorySnapshot,
) -> PlayerInventorySnapshot {
  self.inventory.restore(snapshot)
  self.apply_mode(snapshot.game_mode)
  snapshot
}

///|
pub fn PlayerRuntime::set_game_mode(
  self : PlayerRuntime,
  mode : String,
) -> PlayerInventorySnapshot {
  let snapshot = self.inventory.set_game_mode(mode)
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
  self.flying = !self.flying
  self.velocity_y = 0.0
  self.fall_start_y = None
  self.snapshot()
}

///|
pub fn PlayerRuntime::select_hotbar(
  self : PlayerRuntime,
  index : HotbarIndex,
) -> Unit {
  self.inventory.snapshot = {
    ..self.inventory.snapshot,
    selected_hotbar_index: index,
  }
}

///|
pub fn PlayerRuntime::set_creative_slot(
  self : PlayerRuntime,
  index : HotbarIndex,
  stack : InventoryStack,
) -> Unit {
  guard self.inventory.snapshot.game_mode == "creative" &&
    !self.vitals.dead else { return }
  self.inventory.set_hotbar_slot(index, Some(stack))
}

///|
pub fn PlayerRuntime::replace_selected(
  self : PlayerRuntime,
  stack : InventoryStack,
) -> Unit {
  let selected = self.inventory.snapshot.selected_hotbar_index
  self.inventory.set_hotbar_slot(selected, Some(stack))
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
  guard snapshot.inventory_open &&
    in_survival_mode(snapshot.game_mode) &&
    !self.vitals.dead else {
    return
  }
  let hotbar = snapshot.selected_hotbar_index.value
  let taking = match action {
    Primary | Secondary => snapshot.slots[hotbar] is None
    TakeOne => true
  }
  let from = if taking { index.value } else { hotbar }
  let to = if taking { hotbar } else { index.value }
  guard snapshot.slots[from] is Some(source) else { return }
  let slots = snapshot.slots.copy()
  match slots[to] {
    Some(target) if !source.same_item(target) => {
      guard action is Primary else { return }
      slots.swap(from, to)
    }
    destination => {
      let count = destination.map_or(0, stack => stack.count)
      let requested = match action {
        Primary => source.count
        Secondary if taking => (source.count + 1) / 2
        Secondary | TakeOne => 1
      }
      let moved = requested.min(source.stack_limit() - count)
      guard moved > 0 else { return }
      slots[to] = Some({ ..source, count: count + moved, })
      slots[from] = if moved == source.count {
        None
      } else {
        Some({ ..source, count: source.count - moved, })
      }
    }
  }
  self.inventory.snapshot = { ..snapshot, slots, }
}

///|
pub fn PlayerRuntime::consume_selected(self : PlayerRuntime) -> Bool {
  self.inventory.consume_selected()
}

///|
pub fn PlayerRuntime::set_inventory_open(
  self : PlayerRuntime,
  open : Bool,
) -> PlayerInventorySnapshot {
  self.inventory.set_inventory_open(open)
}
