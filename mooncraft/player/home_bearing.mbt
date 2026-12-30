///|
pub(all) enum HomeTarget {
  Camp
  WorldSpawn
}

///|
/// Horizontal distance in blocks and clockwise radians from the player's
/// forward direction. Within one block there is no turn to indicate.
pub struct HomeBearing {
  target : HomeTarget
  distance : Double
  clockwise : Double?
}

///|
pub fn PlayerRuntime::home_bearing(self : PlayerRuntime) -> HomeBearing {
  fn bearing(target : HomeTarget, x : Double, z : Double) -> HomeBearing {
    let dx = x - self.position[0]
    let dz = z - self.position[2]
    let distance = (dx * dx + dz * dz).sqrt()
    let clockwise = if distance <= 1.0 {
      None
    } else {
      // Movement turns from +X toward +Z; yaw can span many revolutions.
      let turn = 2.0 * @math.PI
      let angle = (@math.atan2(dz, dx) - self.yaw) % turn
      Some((angle + turn) % turn)
    }
    { target, distance, clockwise, }
  }

  match self.camp_spawn {
    Some(pos) => bearing(Camp, pos.x.to_double() + 0.5, pos.z.to_double() + 0.5)
    None => bearing(WorldSpawn, self.spawn_position[0], self.spawn_position[2])
  }
}
