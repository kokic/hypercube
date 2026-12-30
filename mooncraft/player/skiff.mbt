///|
pub const SKIFF_RADIUS : Double = 1.15

///|
pub const SKIFF_SEAT : Double = 0.30

///|
const SKIFF_SPEED : Double = 12.0

///|
const SKIFF_BOARD_REACH : Double = 2.75

///|
priv struct Skiff {
  vx : Double
  vz : Double
}

///|
let moored_skiff : Skiff = { vx: 0.0, vz: 0.0, }

///|
let skiff_barrier : Array[@shape.Box] = [
  @shape.Box::{ min: [0.0F, 0.0F, 0.0F], max: [1.0F, 1.0F, 1.0F], },
]

///|
/// Reserve standing clearance over the turning envelope so a dismount never
/// needs to relocate the rider. The bottom of the hull stays in the water cell.
fn PlayerRuntime::skiff_collider(self : PlayerRuntime) -> PlayerCollider {
  let body = self.collider(height=self.entity_height)
  { ..body, entity_radius: SKIFF_RADIUS, }
}

///|
fn PlayerCollider::skiff_cell(
  self : PlayerCollider,
  x : Int32,
  y : Int32,
  z : Int32,
  water_y : Int32,
) -> Bool {
  if y == water_y {
    @level.is_water_at(self.chunk_map, self.size, x, y, z)
  } else {
    @level.get_block_id(self.chunk_map, self.size, x, y, z) == Some(@schema.AIR_ID)
  }
}

///|
priv enum SkiffBerth {
  Clear
  BlockedByFeature
  Invalid
}

///|
/// The saved hull can overlap the spawn column, generated before the player
/// is constructed. Only its overhead cells need generation provenance.
pub fn skiff_clearance(pos : Array[Double]) -> Array[@schema.BlockPos] {
  let cells : Array[@schema.BlockPos] = []
  let x0 = body_edge(pos[0], -SKIFF_RADIUS).floor().to_int()
  let x1 = body_edge(pos[0], SKIFF_RADIUS).ceil().to_int()
  let z0 = body_edge(pos[2], -SKIFF_RADIUS).floor().to_int()
  let z1 = body_edge(pos[2], SKIFF_RADIUS).ceil().to_int()
  let top = body_edge(pos[1], PLAYER_HEIGHT).ceil().to_int()
  for x in x0..<x1 {
    for z in z0..<z1 {
      for y in (pos[1].floor().to_int() + 1)..<top {
        cells.push(@schema.BlockPos(x, y, z))
      }
    }
  }
  cells
}

///|
/// Only overhead features can warrant relocation. Even then the entire
/// water footprint must still support the hull.
fn PlayerCollider::skiff_berth(
  self : PlayerCollider,
  pos : Array[Double],
  natural_feature? : (Int32, Int32, Int32) -> Bool,
) -> SkiffBerth {
  let (x0, x1) = self.span(pos, 0)
  let (y0, y1) = self.span(pos, 1)
  let (z0, z1) = self.span(pos, 2)
  let water_y = y0.floor().to_int()
  let mut berth = Clear
  for x in x0.floor().to_int()..<x1.ceil().to_int() {
    for z in z0.floor().to_int()..<z1.ceil().to_int() {
      for y in water_y..<y1.ceil().to_int() {
        if self.skiff_cell(x, y, z, water_y) {
          continue
        }
        guard y > water_y && natural_feature is Some(feature) && feature(x, y, z) &&
          @level.get_block_id(self.chunk_map, self.size, x, y, z)
          .bind(@block.lookup_by_internal_id) is Some(block) &&
          !(block.shape is Liquid) else {
          return Invalid
        }
        berth = BlockedByFeature
      }
    }
  }
  berth
}

///|
fn PlayerRuntime::can_reach_skiff(
  self : PlayerRuntime,
  target : Array[Double],
) -> Bool {
  let start = self.position
  let dx = target[0] - start[0]
  let dz = target[2] - start[2]
  guard dx * dx + dz * dz <= SKIFF_BOARD_REACH * SKIFF_BOARD_REACH &&
    start[1] + self.eye_height() > target[1] && start[1] <= target[1] + 1.1 else {
    return false
  }
  let body = self.collider()
  let water_y = target[1].floor().to_int()
  let swimming = start[1].floor().to_int() <= water_y &&
    @level.is_water_at(
      self.chunk_map, self.chunk_size, start[0].floor().to_int(),
      water_y, start[2].floor().to_int(),
    )
  if !swimming {
    guard start[1] + STEP_HEIGHT >= target[1] && self.velocity_y == 0.0 &&
      body.ground_contact(start) is Some(_) else { return false }
  }
  // Cross at the higher end. A ray can see over a wall or through a gap
  // narrower than the rider, so sweep the body without allowing a wall slide.
  let across = [start[0], start[1].max(target[1]), start[2]]
  let feet = across[1].floor().to_int()
  // Sweeps only see new faces. The rider's toes may already overhang lava
  // at the bank, or overlap a neighbouring liquid while treading water.
  let (x0, x1) = body.span(start, 0)
  let (z0, z1) = body.span(start, 2)
  let (_, head) = body.span(across, 1)
  for x in x0.floor().to_int()..<x1.ceil().to_int() {
    for z in z0.floor().to_int()..<z1.ceil().to_int() {
      for y in water_y.min(start[1].floor().to_int())..<head.ceil().to_int() {
        if @level.is_lava_at(body.chunk_map, body.size, x, y, z) {
          return false
        }
      }
    }
  }
  fn query(
    world : PlayerCollider,
    x : Int32,
    y : Int32,
    z : Int32,
  ) -> Array[@shape.Box] {
    guard @level.get_block_id(world.chunk_map, world.size, x, y, z) is Some(id) &&
      @block.lookup_by_internal_id(id) is Some(block) && !block.is_lava() else {
      return skiff_barrier
    }
    if y == feet {
      for below in water_y..<feet {
        if @level.is_lava_at(world.chunk_map, world.size, x, below, z) {
          return skiff_barrier
        }
      }
    }
    @level.bounds_at(block, world.chunk_map, world.size, x, y, z).collision_boxes()
  }
  fn clear(
    pos : Array[Double],
    axis : Int32,
    step : Double,
    lateral : Double,
  ) -> Bool {
    let (_, hit) = body.move_axis(pos, axis, step, lateral~, query~)
    hit.map_or(true, contact => contact.time == 1.0)
  }
  clear(start, 1, across[1] - start[1], 0.0) &&
  clear(across, 0, dx, dz) && clear(across, 2, dz, dx) &&
  clear([target[0], across[1], target[2]], 1, target[1] - across[1], 0.0)
}

///|
fn PlayerRuntime::can_use_skiff(self : PlayerRuntime) -> Bool {
  let inventory = self.inventory.snapshot
  !self.vitals.dead && inventory.game_mode != "spectator" &&
  (!inventory.inventory_open || self.is_boating()) &&
  inventory.held_item() is Some(item) && item.is_skiff()
}

///|
fn PlayerRuntime::board_skiff(
  self : PlayerRuntime,
  hit : @level.RaycastResult,
) -> Bool {
  guard hit.face is PosY && hit.distance > 0.0 &&
    @block.lookup_by_internal_id(hit.internal_id) is Some(block) &&
    block.is_water() else {
    return false
  }
  let (x, _, z) = hit.click
  let target = [
    hit.block.x.to_double() + x.to_double(),
    hit.block.y.to_double() + @genus.LIQUID_MAX_Y.to_double(),
    hit.block.z.to_double() + z.to_double(),
  ]
  guard self.can_reach_skiff(target) &&
    self.skiff_collider().skiff_berth(target) is Clear else { return false }
  self.position = target
  self.sit_in_skiff()
  true
}

///|
/// A terrain edit can invalidate a stationary hull between ticks. Check the
/// same berth before writing a ride and before letting it suspend gravity.
pub fn PlayerRuntime::can_resume_skiff(self : PlayerRuntime) -> Bool {
  self.saved_berth() is Clear
}

///|
fn PlayerRuntime::saved_berth(
  self : PlayerRuntime,
  natural_feature? : (Int32, Int32, Int32) -> Bool,
) -> SkiffBerth {
  let y = self.position[1]
  guard self.can_use_skiff() && !self.flying && self.velocity_y == 0.0 &&
    y == y.floor() + @genus.LIQUID_MAX_Y.to_double() else { return Invalid }
  self.skiff_collider().skiff_berth(self.position, natural_feature?)
}

///|
fn PlayerRuntime::sit_in_skiff(self : PlayerRuntime) -> Unit {
  self.velocity_y = 0.0
  self.fall_start_y = None
  self.on_ground = false
  self.pace = Idle
  self.held_use = Boating(moored_skiff)
  self.refresh_posture()
}

///|
fn Skiff::steer(
  self : Skiff,
  input : MoveInput,
  yaw : Double,
  delta : Double,
) -> Skiff {
  fn axis(positive : Bool, negative : Bool) -> Double {
    if positive == negative { 0.0 } else if positive { 1.0 } else { -1.0 }
  }
  let forward = axis(input.forward, input.back)
  let right = axis(input.right, input.left)
  let driving = forward != 0.0 || right != 0.0
  let speed = if forward != 0.0 && right != 0.0 {
    SKIFF_SPEED / (2.0).sqrt()
  } else {
    SKIFF_SPEED
  }
  let x = @math.cos(yaw)
  let z = @math.sin(yaw)
  let response = if driving { 5.0 } else { 2.5 }
  let blend = 1.0 - @math.exp(-response * delta)
  let vx = self.vx + ((forward * x - right * z) * speed - self.vx) * blend
  let vz = self.vz + ((forward * z + right * x) * speed - self.vz) * blend
  if !driving && vx * vx + vz * vz < 0.0001 {
    moored_skiff
  } else {
    { vx, vz, }
  }
}

///|
fn PlayerRuntime::skiff_motion(
  self : PlayerRuntime,
  skiff : Skiff,
  delta : Double,
) -> PlayerMotion? {
  let hull = self.skiff_collider()
  let pos = self.position
  guard hull.skiff_berth(pos) is Clear else { return None }
  if self.inventory.snapshot.inventory_open {
    return Some(resting_motion(pos))
  }
  let speed = skiff.steer(self.move_intent, self.yaw, delta)
  let water_y = pos[1].floor().to_int()
  let dx = speed.vx * delta
  let dz = speed.vz * delta
  let next = hull.move_horizontal(pos, dx, dz, query=(body, x, y, z) => {
    if body.skiff_cell(x, y, z, water_y) { [] } else { skiff_barrier }
  })
  // Discard the normal component on impact, retaining momentum along the bank.
  self.held_use = Boating({
    vx: if (next[0] - (pos[0] + dx)).abs() > 1.0e-8 { 0.0 } else { speed.vx },
    vz: if (next[2] - (pos[2] + dz)).abs() > 1.0e-8 { 0.0 } else { speed.vz },
  })
  Some(resting_motion(next))
}
