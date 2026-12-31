///|
priv struct FlyingArrow {
  position : FixedArray[Double]
  velocity : FixedArray[Double]
  damage : Int32
  recovery : FixedArray[Double]?
  remaining : Double
}

///|
const ARROW_GRAVITY : Double = 16.0

///|
const ARROW_RADIUS : Double = 0.03125

///|
fn GameRuntime::launch_arrow(
  self : GameRuntime,
  charge : Double,
  recoverable : Bool,
) -> Unit {
  let eye = self.player_camera()
  let speed = 9.0 + 21.0 * charge
  let dir = eye.direction
  self.arrows.push({
    position: eye.position,
    velocity: [dir[0] * speed, dir[1] * speed, dir[2] * speed],
    damage: if charge >= 1.0 { 2 } else { 1 },
    recovery: if recoverable { Some(eye.position) } else { None },
    remaining: 6.0,
  })
}

///|
fn GameRuntime::arrow_drop_site(
  self : GameRuntime,
  previous : FixedArray[Double],
  pos : FixedArray[Double],
  offset : FixedArray[Double],
  end : FixedArray[Double],
) -> FixedArray[Double] {
  // The loose stack is wider than the shaft. Sweep it separately so it can
  // stop short of a wall/floor corner without widening the combat hitbox.
  let chunks = self.chunk_runtime
  let travel = self.world.projectile_travel(
    chunks.chunk_map, chunks.chunk_size, pos, offset, @player.DROP_SIZE * 0.5 + 0.0001,
  )
  let t = travel.fraction()
  if t == 1.0 {
    end
  } else if t == 0.0 {
    previous
  } else {
    [pos[0] + offset[0] * t, pos[1] + offset[1] * t, pos[2] + offset[2] * t]
  }
}

///|
fn GameRuntime::advance_arrow(
  self : GameRuntime,
  arrow : FlyingArrow,
  delta : Double,
) -> FlyingArrow? {
  let chunks = self.chunk_runtime
  let duration = delta.min(arrow.remaining)
  // Subdivide only for curvature. Every chord is swept over its full length.
  let steps = (duration * 60.0).ceil().to_int()
  let dt = duration / steps.to_double()
  let dv = ARROW_GRAVITY * dt
  let vx = arrow.velocity[0]
  let vz = arrow.velocity[2]
  for i = 0, pos = arrow.position, vy = arrow.velocity[1], recovery = arrow.recovery; i < steps; {
    let offset : FixedArray[Double] = [vx * dt, (vy - dv * 0.5) * dt, vz * dt]
    let terrain = self.world.projectile_travel(
      chunks.chunk_map, chunks.chunk_size, pos, offset, ARROW_RADIUS,
    )
    if self.mob_runtime.projectile_target(pos, offset, ARROW_RADIUS, terrain)
      is Some(target) {
      self.strike_target(target, arrow.damage)
      return None
    }
    if terrain is Unloaded(_) { return None }
    let next : FixedArray[Double] = [
      pos[0] + offset[0], pos[1] + offset[1], pos[2] + offset[2],
    ]
    let site = recovery.map(previous => self.arrow_drop_site(previous, pos, offset, next))
    if terrain is Collision(_) {
      // A narrow passage may have left the last usable point several ticks
      // behind. Its column can unload or a new block can now occupy it.
      let radius = @player.DROP_SIZE * 0.5
      if site is Some(center) && self.world.projectile_travel(
          chunks.chunk_map, chunks.chunk_size, center, [0.0, 0.0, 0.0], radius,
        ) is Free {
        let drop = @player.DroppedItem::spawn_at(
          @player.InventoryStack::new(@item.ARROW, @item.Item),
          center[0], center[1] - radius, center[2],
        )
        self.dropped_items.push(drop)
      }
      return None
    }
    continue i + 1, next, vy - dv, site
  } nobreak {
    guard arrow.remaining > duration else { return None }
    Some({
      ..arrow,
      position: pos,
      velocity: [vx, vy, vz],
      recovery,
      remaining: arrow.remaining - duration,
    })
  }
}

///|
fn GameRuntime::advance_arrows(self : GameRuntime, delta : Double) -> Unit {
  guard delta > 0.0 && !self.arrows.is_empty() else { return }
  let flying = []
  for arrow in self.arrows {
    if self.advance_arrow(arrow, delta) is Some(next) {
      flying.push(next)
    }
  }
  self.arrows = flying
}
