///|
priv struct WaterContact {
  x : Double
  z : Double
  // None when the column continues above the swept body.
  surface : Double?
}

///|
fn water_contact(
  chunks : @chunk.ChunkRuntime,
  pos : Array[Double],
  radius : Double,
  scan_top : Double,
) -> WaterContact? {
  let map = chunks.chunk_map()
  let size = chunks.chunk_size
  let (x, y, z) = (pos[0], pos[1], pos[2])
  let foot = y.floor().to_int()
  // Check the center first so passing a seam in a lake doesn't move the wake.
  let cx = x.floor().to_int()
  let cz = z.floor().to_int()
  fn column(wx : Int32, wz : Int32) -> WaterContact? {
    guard @level.is_water_at(map, size, wx, foot, wz) else { None }
    let surface = for wy in foot..<=scan_top.floor().to_int() {
      if !@level.is_water_at(map, size, wx, wy + 1, wz) {
        break Some(wy.to_double() + @genus.LIQUID_MAX_Y.to_double())
      }
    } nobreak {
      None
    }
    if surface is Some(top) && y >= top {
      return None
    }
    Some({
      x: x.clamp(min=wx.to_double(), max=wx.to_double() + 1.0),
      z: z.clamp(min=wz.to_double(), max=wz.to_double() + 1.0),
      surface,
    })
  }
  if column(cx, cz) is Some(hit) {
    return Some(hit)
  }
  // Compare centers against expanded cells to exclude exact edge contact.
  fn overlaps(coord : Double, cell : Int32) -> Bool {
    coord > cell.to_double() - radius && coord < (cell + 1).to_double() + radius
  }
  for wx in (x - radius).floor().to_int()..<(x + radius).ceil().to_int() {
    for wz in (z - radius).floor().to_int()..<(z + radius).ceil().to_int() {
      if (wx != cx || wz != cz) &&
        overlaps(x, wx) &&
        overlaps(z, wz) &&
        column(wx, wz) is Some(hit) {
        return Some(hit)
      }
    }
  }
  None
}

///|
let water_random : @random.Rand = @util.random_time_based()

///|
fn drop_direction(i : Int32, count : Int32) -> (Double, Double) {
  let angle = 2.0 *
    @math.PI *
    (i.to_double() + water_random.double()) /
    count.to_double()
  (@math.cos(angle), @math.sin(angle))
}

///|
fn water_drop_color(i : Int32) -> Int32 {
  if i % 3 == 0 {
    0xd4f6ff
  } else {
    0x73c6ff
  }
}

///|
fn splash(x : Double, y : Double, z : Double, speed : Double) -> Unit {
  let power = (speed / 16.0).min(1.0)
  let count = 6 + (22.0 * power).to_int()
  let gravity = 18.0
  for i in 0..<count {
    let (nx, nz) = drop_direction(i, count)
    let outward = 0.55 + (0.6 + power) * water_random.double()
    let lift = 1.2 + (1.0 + 3.4 * power) * water_random.double()
    emit_particle(
      x + nx * 0.18,
      y,
      z + nz * 0.18,
      nx * outward,
      lift,
      nz * outward,
      gravity,
      2.0 * lift / gravity,
      0.035 + 0.045 * water_random.double(),
      water_drop_color(i),
    )
  }
}

///|
fn GameRuntime::observe_water(
  self : GameRuntime,
  before : Array[Double],
  fall_speed : Double,
  player : @player.PlayerSnapshot,
  delta : Double,
) -> Unit {
  guard delta > 0.0 else { return }
  let pos = player.position
  let (dx, dy, dz) = (
    pos[0] - before[0],
    pos[1] - before[1],
    pos[2] - before[2],
  )
  let moving = dx != 0.0 || dy != 0.0 || dz != 0.0
  let horizontal = (dx * dx + dz * dz).sqrt()
  let travel = (horizontal * horizontal + dy * dy).sqrt()
  let active = !player.dead && player.game_mode != "spectator"
  let boating = self.player_runtime.is_boating()
  let unsupported = !player.on_ground && !player.flying
  let eye = pos[1] + self.player_runtime.eye_height()
  let radius = player.entity_radius
  // A fast fall can finish several cells below the surface in a single step.
  // Use that same contact for the body even when treading in place.
  let contact = if active && !boating && (moving || unsupported) {
    water_contact(
      self.chunk_runtime,
      Array::from_fixed_array(pos),
      radius,
      eye.max(before[1]),
    )
  } else {
    None
  }
  self.swim = if unsupported && contact is Some(hit) {
    let depth = hit.surface.map_or(player.entity_height, y => y - pos[1])
    let forward = dx * @math.cos(player.yaw) + dz * @math.sin(player.yaw)
    Some(
      advance_swim(self.swim, depth / player.entity_height, travel, forward, dy, delta),
    )
  } else {
    None
  }
  guard moving && active else { return }
  fn wake(x : Double, y : Double, z : Double, radius : Double) -> Unit {
    guard horizontal > 0.0 &&
      water_random.double() < (horizontal * 1.5).min(7.0 * delta) else {
      return
    }
    for sign in [-1.0, 1.0] {
      let nx = -sign * dz / horizontal
      let nz = sign * dx / horizontal
      emit_particle(
        x + nx * radius,
        y + 0.015,
        z + nz * radius,
        nx * 0.55,
        0.0,
        nz * 0.55,
        0.0,
        0.38,
        0.052,
        0xbce9ff,
      )
    }
  }
  // The hull rides exactly on the surface, outside the swimmer contact volume.
  if boating {
    wake(pos[0], pos[1], pos[2], @player.SKIFF_RADIUS * 0.55)
    return
  }
  guard contact is Some(hit) else { return }
  if hit.surface is Some(y) {
    if (before[1] >= y || eye >= y) &&
      water_contact(self.chunk_runtime, before, radius, before[1]) is None {
      let impact = fall_speed.max(-dy / delta).max(0.0) +
        0.35 * horizontal / delta
      if impact > 0.7 {
        splash(hit.x, y, hit.z, impact)
      }
      return
    }
    if eye >= y {
      wake(hit.x, y, hit.z, radius)
      return
    }
  }
  if water_random.double() < (travel * 1.25).min(6.0 * delta) {
    let angle = water_random.double() * 2.0 * @math.PI
    emit_particle(
      hit.x + radius * @math.cos(angle),
      eye - 0.55,
      hit.z + radius * @math.sin(angle),
      0.0,
      0.85,
      0.0,
      0.0,
      0.6,
      0.03 + 0.03 * water_random.double(),
      0xa1ebff,
    )
  }
}
