///|
let fishing_random : @random.Rand = @util.random_time_based()

///|
priv enum Hook {
  Waiting(Double)
  Biting(Double)
}

///|
priv struct FishingLine {
  spot : FishingSpot
  hook : Hook
}

///|
priv struct Bobber {
  x : Double
  y : Double
  z : Double
  biting : Bool
}

///|
fn GameRuntime::bobber(self : GameRuntime) -> Bobber? {
  self.fishing.map(line => {
    let lift = match line.hook {
      Waiting(t) => 0.07 + 0.035 * @math.sin(4.5 * t)
      Biting(t) => -0.14 + 0.025 * @math.sin(22.0 * t)
    }
    Bobber::{
      x: line.spot.x,
      y: line.spot.y + lift,
      z: line.spot.z,
      biting: line.hook is Biting(_),
    }
  })
}

///|
fn GameRuntime::cast_line(
  self : GameRuntime,
  inventory : @player.PlayerInventorySnapshot,
  target : @level.RaycastResult?,
) -> Unit {
  guard inventory.game_mode == "survival" else {
    self.interaction_hint = Some("Switch to Survival to fish")
    return
  }
  guard target is Some(hit) && self.fishing_target(hit) is Some(spot) else {
    self.interaction_hint = Some("Aim at a nearby water surface to cast")
    return
  }
  self.fishing = Some({ spot, hook: Waiting(3.0 + 4.0 * fishing_random.double()) })
  self.start_hand_action(Tool, inventory)
  splash(spot.x, spot.y, spot.z, 1.5)
  self.interaction_hint = Some("Right-click when the float dips")
}

///|
fn GameRuntime::refresh_fishing(self : GameRuntime) -> FishingLine? {
  guard self.fishing is Some(line) else { return None }
  let inventory = self.player_runtime.inventory_snapshot()
  guard !self.player_runtime.vitals().dead && inventory.game_mode == "survival" &&
    !inventory.inventory_open && inventory.held_item() is Some(rod) &&
    rod.is_fishing_rod() else {
    self.fishing = None
    return None
  }
  guard self.can_fish(line.spot) else {
    self.fishing = None
    self.interaction_hint = Some("Lost the line")
    return None
  }
  Some(line)
}

///|
fn GameRuntime::advance_fishing(self : GameRuntime, delta : Double) -> Unit {
  guard self.refresh_fishing() is Some(line) else { return }
  let spot = line.spot
  let hook : Hook = match line.hook {
    Waiting(t) if t > delta => Waiting(t - delta)
    Waiting(t) => {
      splash(spot.x, spot.y, spot.z, 6.0)
      self.interaction_hint = Some("Bite! Right-click to reel in")
      Biting(1.75 + t - delta)
    }
    Biting(t) if t > delta => Biting(t - delta)
    Biting(_) => {
      self.fishing = None
      self.interaction_hint = Some("The fish got away. Cast again")
      return
    }
  }
  self.fishing = Some({ spot, hook })
}

///|
fn GameRuntime::reel_in(
  self : GameRuntime,
  inventory : @player.PlayerInventorySnapshot,
) -> Unit {
  guard self.refresh_fishing() is Some(line) else { return }
  self.fishing = None
  self.start_hand_action(Tool, inventory)
  let spot = line.spot
  guard line.hook is Biting(_) else {
    self.interaction_hint = Some("Reeled in before a bite")
    return
  }
  let fish = @item.caught_fish()
  self.dropped_items.push(self.player_runtime.land_catch(fish, spot.x, spot.z))
  splash(spot.x, spot.y, spot.z, 4.0)
  self.interaction_hint = Some("Caught \{@i18n.item_display_name(fish.name)}")
}
