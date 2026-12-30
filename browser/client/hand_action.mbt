///|
#derive(Eq)
priv enum HandActionKind {
  Strike
  Place
  Eat
  Bucket
  Tool
}

///|
priv struct HandAction {
  kind : HandActionKind
  slot : @player.HotbarIndex
  held : @item.UseTarget?
  progress : Double
}

///|
fn GameRuntime::start_hand_action(
  self : GameRuntime,
  kind : HandActionKind,
  before : @player.PlayerInventorySnapshot,
) -> Unit {
  let slot = before.selected_hotbar_index
  // A second use before contact shares the stroke, not the outgoing item:
  // a quickly emptied bucket may already have changed contents twice.
  let progress = match self.hand_action {
    Some(active) if active.slot.value == slot.value && active.kind == kind &&
      active.progress < 0.5 => active.progress
    _ => 0.0
  }
  self.hand_action = Some({ kind, slot, held: before.held_item(), progress })
}

///|
fn HandAction::advance(
  self : HandAction,
  player : @player.PlayerRuntime,
  delta : Double,
) -> HandAction? {
  let inventory = player.inventory_snapshot()
  guard !player.vitals().dead && inventory.game_mode != "spectator" &&
    !inventory.inventory_open &&
    inventory.selected_hotbar_index.value == self.slot.value else {
    return None
  }
  let duration = match self.kind {
    Strike => 0.32
    Place => 0.27
    Eat => 0.76
    Bucket => 0.42
    Tool => 0.36
  }
  let progress = self.progress + delta / duration
  if progress < 1.0 { Some({ ..self, progress, }) } else { None }
}

///|
fn HandAction::reach(self : HandAction) -> Double {
  @math.sin(@math.PI * self.progress)
}

///|
fn HandAction::bite(self : HandAction) -> Double {
  @math.sin(6.0 * @math.PI * self.progress)
}

///|
fn GameRuntime::displayed_item(self : GameRuntime) -> @item.UseTarget? {
  // The inventory has already committed the use, including a final serving
  // or a bucket exchange. Only the rendering grip keeps the outgoing model.
  match self.hand_action {
    Some(action) => action.held
    None => self.player_runtime.inventory_snapshot().held_item()
  }
}
