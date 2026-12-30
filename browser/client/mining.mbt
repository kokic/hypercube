///|
priv struct MiningProgress {
  block : @schema.BlockPos
  id : @schema.InternalID
  progress : Double
}

///|
priv enum Mining {
  Released
  Held(MiningProgress?)
}

///|
fn GameRuntime::advance_mining(self : GameRuntime, delta : Double) -> Mining {
  guard self.mining is Held(previous) else { Released }
  let inventory = self.player_runtime.inventory_snapshot()
  guard inventory.game_mode == "survival" &&
    !inventory.inventory_open &&
    !self.player_runtime.vitals().dead else {
    Released
  }
  self.mine_target(inventory, previous, delta)
}

///|
fn GameRuntime::mine_target(
  self : GameRuntime,
  inventory : @player.PlayerInventorySnapshot,
  previous : MiningProgress?,
  delta : Double,
) -> Mining {
  guard self.raycast(self.player_camera()) is Some(hit) &&
    @block.mining_seconds(hit.internal_id, inventory.held_item())
    is Some(seconds) else {
    Held(None)
  }
  if self.refuse_container_edit(hit.block.x, hit.block.y, hit.block.z) {
    return Released
  }
  // Looking at another face of the same block preserves the work, but
  // replacing the block at those coordinates starts a new excavation.
  let completed = match previous {
    Some(target) if target.id == hit.internal_id && target.block == hit.block =>
      target.progress
    _ => 0.0
  }
  let progress = completed + delta / seconds
  if progress >= 1.0 {
    self.break_target(hit, inventory)
    return Held(None)
  }
  if !(self.hand_action is Some({ kind: Strike, .. })) {
    self.start_hand_action(Strike, inventory)
    self.emit_mining_chips(hit)
  }
  Held(Some({ block: hit.block, id: hit.internal_id, progress, }))
}
