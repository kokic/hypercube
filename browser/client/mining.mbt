///|
priv struct MiningProgress {
  hit : @level.RaycastResult
  progress : Double
}

///|
priv enum Mining {
  Released
  Held(MiningProgress?)
}

///|
priv enum PrimaryInput {
  Press
  Hold(MiningProgress?, Double)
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
  self.survival_primary(inventory, Hold(previous, delta))
}

///|
fn GameRuntime::strike_target(
  self : GameRuntime,
  target : @mob.CombatTarget,
  damage : Int32,
) -> Unit {
  guard self.mob_runtime.strike(target, damage~) is Some(hit) else { return }
  self.sounds.push(melee_hit_sound)
  if hit is Defeated(drop) {
    self.dropped_items.push(drop)
  }
}

///|
fn GameRuntime::survival_primary(
  self : GameRuntime,
  inventory : @player.PlayerInventorySnapshot,
  input : PrimaryInput,
) -> Mining {
  let eye = self.player_camera()
  let trace = self.aim(eye)
  if self.mob_runtime.melee_target(eye, trace.obstruction()) is Some(target) {
    // A resident crossing an ongoing dig interrupts it, but only a new
    // press strikes. Holding after a kill must not mine the wall behind it.
    if input is Press {
      let damage = @item.melee_damage(inventory.held_item())
      self.start_hand_action(Strike, inventory)
      self.strike_target(target, damage)
    }
    return Released
  }
  guard trace is Hit(hit) &&
    @block.mining_seconds(hit.internal_id, inventory.held_item())
    is Some(seconds) else {
    Held(None)
  }
  if self.refuse_container_edit(hit.block.x, hit.block.y, hit.block.z) {
    return Released
  }
  // Looking at another face of the same block preserves the work, but
  // replacing the block at those coordinates starts a new excavation.
  let progress = match input {
    Press => 0.0
    Hold(previous, delta) => {
      let completed = match previous {
        Some({ hit: last, progress }) if last.internal_id == hit.internal_id &&
          last.block == hit.block => progress
        _ => 0.0
      }
      completed + delta / seconds
    }
  }
  if progress >= 1.0 {
    self.break_target(hit, inventory)
    return Held(None)
  }
  if !(self.hand_action is Some({ kind: Strike, .. })) {
    self.start_hand_action(Strike, inventory)
    self.emit_mining_chips(hit)
  }
  Held(Some({ hit, progress }))
}
