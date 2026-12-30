///|
fn GameRuntime::compass_texture(self : GameRuntime) -> String {
  let turns = match self.player_runtime.home_bearing().clockwise {
    Some(angle) => angle / (2.0 * @math.PI)
    // At the destination, spin once every two seconds rather than pointing
    // in an arbitrary direction as the player crosses the centre.
    None => self.world.day_ticks() / (2.0 * @level.TICKS_PER_SECOND.to_double())
  }
  let frames = @item.compass_frames
  frames[(turns * frames.length().to_double()).round().to_int() % frames.length()]
}

///|
fn GameRuntime::compass_hint(self : GameRuntime) -> String {
  let bearing = self.player_runtime.home_bearing()
  let target = match bearing.target {
    Camp => "Camp cot"
    WorldSpawn => "World spawn"
  }
  guard bearing.clockwise is Some(_) else { "\{target} · Here (≤1 block horizontally)" }
  let distance = bearing.distance.round().to_int64()
  let unit = if distance == 1L { "block" } else { "blocks" }
  "\{target} · \{distance} \{unit} horizontally"
}
