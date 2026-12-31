///|
fn GameRuntime::held_light_source(self : GameRuntime) -> @level.HeldLightSource? {
  let player = self.player_runtime
  let inventory = player.inventory_snapshot()
  guard !player.vitals().dead && !player.is_boating() &&
    inventory.game_mode != "spectator" else { None }
  // Use committed equipment, not a placement stroke showing a spent lantern.
  // Both slots share the same source cell, even when the hand changes tools.
  let source = match inventory.belt_lantern {
    None => inventory.selected_lantern()
    belt => belt
  }
  guard source is Some(lantern) else { None }
  let eye = self.player_eye()
  Some({
    pos: @schema.BlockPos(
      eye[0].floor().to_int(),
      eye[1].floor().to_int(),
      eye[2].floor().to_int(),
    ),
    intensity: lantern.luminance,
  })
}

///|
/// Advance the whole runtime one frame.
fn GameRuntime::tick(
  self : GameRuntime,
  registry : @block.RenderRegistry,
  delta : Double,
) -> GameFrame {
  let previous_tick = self.world.day_ticks().to_int()
  self.world.advance_time(delta)
  self.chunk_runtime.advance_furnaces(previous_tick)
  // Only sweep this movement step, never a spawn, load or teleport between ticks.
  let before = self.player_runtime.position()
  if self.player_runtime.collision_radius(delta) is Some(radius) {
    self.chunk_runtime.prepare_collision_columns(before[0], before[2], radius)
  }
  let fall_speed = -self.player_runtime.velocity_y()
  let was_boating = self.player_runtime.is_boating()
  self.player_runtime.tick(delta)
  // Sweep against the last rendered bodies before the next lunge or bite.
  self.advance_arrows(delta)
  self.mob_runtime.tick_encounters(
    self.chunk_runtime,
    self.player_runtime,
    delta,
    event => self.sound_encounter(event),
  )
  let player = self.player_runtime.snapshot()
  if was_boating && !self.player_runtime.is_boating() && !player.dead {
    if self.inventory_panel is FieldMap(_) {
      self.close_inventory()
    }
    self.interaction_hint = Some("Skiff packed: no open water here")
  }
  if delta > 0.0 && !self.dropped_items.is_empty() {
    let mut picked_up = false
    let on_pickup = () => { picked_up = true }
    self.dropped_items = self.player_runtime.tick_dropped_items(
      self.dropped_items,
      delta,
      on_pickup,
      merge=previous_tick / 5 != self.world.day_ticks().to_int() / 5,
    )
    if picked_up {
      self.sounds.push(pickup_sound)
    }
  }
  self.gait = self.gait.advance(before, player, delta)
  self.ground_trail.observe(
    self.player_runtime,
    before,
    fall_speed,
    dust => self.emit_ground_dust(dust),
    id => self.sound_contact(id, Step),
    delta~,
  )
  if self.hand_action is Some(action) {
    self.hand_action = action.advance(self.player_runtime, delta)
  }
  self.mining = self.advance_mining(delta)
  self.advance_placement(delta)
  self.chunk_runtime.grow_plants(previous_tick, self.player_runtime)
  self.observe_water(before, fall_speed, player, delta)
  let sunlight = Sunlight::at(self.world.day_ticks())
  self.emit_vegetation_particles(player.position, previous_tick, sunlight)
  self.emit_heat_particles(player.position, previous_tick)
  let player_x = player.position[0].floor().to_int()
  let player_y = player.position[1].floor().to_int()
  let player_z = player.position[2].floor().to_int()
  let weather = self.world.weather_at(player_x, player_y, player_z)
  let address = @level.BlockAddress::new(
    self.chunk_runtime.chunk_size,
    player_x,
    player_y,
    player_z,
  )
  let chunk = self.chunk_runtime.tick(
    registry,
    address.cx,
    address.cz,
    center_y=player_y,
  )
  self.advance_fishing(delta)
  let contents = self.refresh_inventory_access()
  let held_light = self.chunk_runtime.update_held_light(self.held_light_source())
  let interaction_hint = self.interaction_hint
  self.interaction_hint = None
  {
    chunk,
    held_light,
    player,
    inventory: self.inventory_view(contents~),
    interaction_hint,
    render_distance: self.chunk_runtime.render_distance(),
    sunlight,
    overcast: !(weather is Clear),
    precipitation: self.precipitation.tick(
      self.chunk_runtime,
      weather,
      player.position,
      delta,
    ),
  }
}
