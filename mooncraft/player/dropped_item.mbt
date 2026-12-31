///|
/// A stack in world space. Y is the bottom of its collision box, independent
/// of any motion applied to the mesh by the renderer.
#derive(Debug, ToJson, FromJson)
pub(all) struct DroppedItem {
  stack : InventoryStack
  x : Double
  y : Double
  z : Double
  velocity_y : Double
  throw_yaw : Double?
  pickup_delay : Double
}

///|
pub extend DroppedItem with Debug::{to_repr}

///|
pub extend DroppedItem with ToJson::{to_json}

///|
pub extend DroppedItem with FromJson::{from_json}

///|
pub const DROP_SIZE : Double = 0.25

///|
const DROP_INITIAL_VELOCITY_Y : Double = 2.4

///|
const DROP_PICKUP_DELAY : Double = 0.5

///|
const THROW_SPEED : Double = 8.0

///|
pub fn DroppedItem::has_valid_motion(self : DroppedItem) -> Bool {
  self.throw_yaw.map_or(true, yaw => yaw.is_finite()) &&
  self.velocity_y >= -TERMINAL_VELOCITY &&
  self.velocity_y <= DROP_INITIAL_VELOCITY_Y &&
  self.pickup_delay >= 0.0 &&
  self.pickup_delay <= DROP_PICKUP_DELAY
}

///|
pub fn DroppedItem::spawn(
  stack : InventoryStack,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> DroppedItem {
  DroppedItem::spawn_at(
    stack,
    wx.to_double() + 0.5,
    wy.to_double() + (1.0 - DROP_SIZE) * 0.5,
    wz.to_double() + 0.5,
  )
}

///|
pub fn DroppedItem::spawn_at(
  stack : InventoryStack,
  x : Double,
  y : Double,
  z : Double,
) -> DroppedItem {
  {
    stack,
    x,
    y,
    z,
    velocity_y: DROP_INITIAL_VELOCITY_Y,
    throw_yaw: None,
    pickup_delay: DROP_PICKUP_DELAY,
  }
}

///|
/// Release the reeled stack within arm's reach, on the player's side of any
/// railing. Allow pickup before gravity carries it below the bank.
pub fn PlayerRuntime::land_catch(
  self : PlayerRuntime,
  fish : @item.Item,
  x : Double,
  z : Double,
) -> DroppedItem {
  let dx = x - self.position[0]
  let dz = z - self.position[2]
  let reach = 0.9
  let scale = reach / (dx * dx + dz * dz).sqrt().max(reach)
  let hand = self.collider().move_horizontal(self.position, dx * scale, dz * scale)
  {
    stack: { target: KnownItem(fish), count: 1 },
    x: hand[0],
    y: hand[1] + 1.0,
    z: hand[2],
    velocity_y: DROP_INITIAL_VELOCITY_Y,
    throw_yaw: None,
    pickup_delay: 0.25,
  }
}

///|
/// Start inside the player's body so the first step also sweeps the wall
/// directly in front of the hand.
pub fn PlayerRuntime::drop_selected(self : PlayerRuntime) -> DroppedItem? {
  guard self.take_selected() is Some(stack) else { None }
  Some({
    stack,
    x: self.position[0],
    y: self.position[1] + 1.0,
    z: self.position[2],
    velocity_y: DROP_INITIAL_VELOCITY_Y,
    throw_yaw: Some(self.yaw),
    pickup_delay: DROP_PICKUP_DELAY,
  })
}

///|
fn PlayerCollider::drop_sweep_clear(
  self : PlayerCollider,
  pos : Array[Double],
  axis : Int32,
  delta : Double,
  lateral : Double,
) -> Bool {
  let (_, hit) = self.move_axis(pos, axis, delta, lateral~)
  hit.map_or(true, contact => contact.time == 1.0)
}

///|
fn PlayerCollider::drop_across_clear(
  self : PlayerCollider,
  pos : Array[Double],
  dx : Double,
  dz : Double,
) -> Bool {
  self.drop_sweep_clear(pos, 0, dx, dz) && self.drop_sweep_clear(pos, 2, dz, dx)
}

///|
fn DroppedItem::within_reach(
  self : DroppedItem,
  player : PlayerRuntime,
  collider : PlayerCollider,
) -> Bool {
  let dx = player.position[0] - self.x
  let dz = player.position[2] - self.z
  let reach = player.entity_radius + 1.0
  let feet = player.position[1]
  let head = feet + player.body_height()
  guard dx * dx + dz * dz <= reach * reach &&
    self.y + DROP_SIZE >= feet - 0.5 && self.y <= head + 0.5 else {
    false
  }
  // Cross at the higher end so a supporting step is not an obstruction.
  // Outside the player's height, the vertical leg must also clear the floor
  // or ceiling. Sweep the drop itself, without sliding around corners.
  if self.y < feet {
    let base = [self.x, self.y, self.z]
    guard collider.drop_sweep_clear(base, 1, feet - self.y, 0.0) else {
      return false
    }
  } else if self.y + DROP_SIZE > head {
    let top = [player.position[0], head - DROP_SIZE, player.position[2]]
    guard collider.drop_sweep_clear(top, 1, self.y - top[1], 0.0) else {
      return false
    }
  }
  let across = [self.x, self.y.max(feet), self.z]
  collider.drop_across_clear(across, dx, dz)
}

///|
/// An unloaded neighbour blocks a throw, push or merge, not gravity or pickup in
/// the current column. At render distance zero it may never stream in.
fn PlayerCollider::drop_path_loaded(
  self : PlayerCollider,
  column : @level.BlockAddress,
  pos : Array[Double],
  x : Double,
  z : Double,
  radius~ : Double = self.entity_radius,
) -> Bool {
  let size = self.size.to_double()
  fn span(start : Double, end : Double) -> (Int32, Int32) {
    let lo = start.min(end) - radius
    let hi = start.max(end) + radius
    ((lo / size).floor().to_int(), (hi / size).ceil().to_int())
  }
  let (x0, x1) = span(pos[0], x)
  let (z0, z1) = span(pos[2], z)
  for cx in x0..<x1 {
    for cz in z0..<z1 {
      if cx == column.cx && cz == column.cz {
        continue
      }
      let key = @level.chunk_key_by_chunk_xyz(cx, column.cy, cz)
      guard self.chunk_map.contains(key) else { return false }
    }
  }
  true
}

///|
priv struct DropOverlap {
  min : FixedArray[Double]
  max : FixedArray[Double]
}

///|
/// Only boxes already penetrating the drop contribute to the exit distances.
/// Touching the floor or sliding along a wall must not push the drop away.
fn PlayerCollider::drop_overlap(
  self : PlayerCollider,
  pos : Array[Double],
) -> DropOverlap? {
  let (x0, x1) = self.span(pos, 0)
  let (y0, y1) = self.span(pos, 1)
  let (z0, z1) = self.span(pos, 2)
  let mut overlap : DropOverlap? = None
  for x in x0.floor().to_int()..<x1.ceil().to_int() {
    for y in y0.floor().to_int()..<y1.ceil().to_int() {
      for z in z0.floor().to_int()..<z1.ceil().to_int() {
        for box in self.block_boxes_at(x, y, z) {
          let left = x.to_double() + box.min[0].to_double()
          let right = x.to_double() + box.max[0].to_double()
          let bottom = y.to_double() + box.min[1].to_double()
          let top = y.to_double() + box.max[1].to_double()
          let back = z.to_double() + box.min[2].to_double()
          let front = z.to_double() + box.max[2].to_double()
          guard left < x1 && right > x0 &&
            bottom < y1 && top > y0 &&
            back < z1 && front > z0 else { continue }
          overlap = match overlap {
            None => Some({ min: [left, bottom, back], max: [right, top, front], })
            Some(b) => Some({
              min: [left.min(b.min[0]), bottom.min(b.min[1]), back.min(b.min[2])],
              max: [right.max(b.max[0]), top.max(b.max[1]), front.max(b.max[2])],
            })
          }
        }
      }
    }
  }
  overlap
}

///|
priv struct DropExit {
  distance : Double
  position : Array[Double]
}

///|
/// Building or growth can enclose a stationary drop between sweeps. Leave
/// through the nearest face without crossing any new obstacle along the way.
fn PlayerCollider::clear_drop(
  self : PlayerCollider,
  pos : Array[Double],
  column : @level.BlockAddress,
  min_y : Int32,
) -> Array[Double]? {
  guard self.drop_overlap(pos) is Some(box) else { return Some(pos) }
  let mut nearest : DropExit? = None
  for axis in [1, 0, 2] {
    let (lo, hi) = self.span(pos, axis)
    let targets = if axis == 1 {
      [box.max[1], box.min[1] - self.entity_height]
    } else {
      [box.max[axis] + self.entity_radius, box.min[axis] - self.entity_radius]
    }
    for target in targets {
      let step = target - pos[axis]
      if nearest is Some(best) && best.distance <= step.abs() {
        continue
      }
      let position = pos.copy()
      position[axis] = target
      guard position[1] >= min_y.to_double() &&
        self.drop_path_loaded(column, pos, position[0], position[2]) else {
        continue
      }
      let start = if step > 0.0 { hi } else { lo }
      if self.first_face(pos, axis, start, step, 0.0) is Some(hit) &&
        hit.time < 1.0 {
        continue
      }
      nearest = Some({ distance: step.abs(), position, })
    }
  }
  nearest.map(exit => exit.position)
}

///|
fn DroppedItem::move_horizontal(
  self : DroppedItem,
  collider : PlayerCollider,
  column : @level.BlockAddress,
  pos : Array[Double],
  delta : Double,
) -> Array[Double] {
  guard self.throw_yaw is Some(yaw) else { return pos }
  let distance = THROW_SPEED * delta
  let dx = @math.cos(yaw) * distance
  let dz = @math.sin(yaw) * distance
  guard collider.drop_path_loaded(column, pos, pos[0] + dx, pos[2] + dz) else {
    return pos
  }
  collider.move_horizontal(pos, dx, dz)
}

///|
/// A neighbour can unload after this pass. Don't consolidate onto a footprint
/// straddling two columns or a border support whose shape can then change.
fn PlayerCollider::drop_floor_is_local(
  self : PlayerCollider,
  column : @level.BlockAddress,
  pos : Array[Double],
) -> Bool {
  let (x0, x1) = self.span(pos, 0)
  let (z0, z1) = self.span(pos, 2)
  let y = pos[1].ceil().to_int() - 1
  let last = self.size - 1
  for x in x0.floor().to_int()..<x1.ceil().to_int() {
    for z in z0.floor().to_int()..<z1.ceil().to_int() {
      let floor = @level.BlockAddress::new(self.size, x, y, z)
      guard floor.cx == column.cx && floor.cz == column.cz else { return false }
      if (floor.x == 0 || floor.x == last || floor.z == 0 || floor.z == last) &&
        @level.get_block_id(self.chunk_map, self.size, x, y, z) is Some(id) &&
        @block.lookup_by_internal_id(id) is Some(block) && block.is_connected() {
        return false
      }
    }
  }
  true
}

///|
#derive(Eq, Hash)
priv struct DropCell {
  x : Int32
  y : Int32
  z : Int32
  name : @schema.UniqueID
}

///|
/// Only earlier, unfilled stacks are indexed. Filling a stack retires its
/// index; a partial transfer never moves the remainder from its own position.
fn PlayerCollider::merge_drop(
  self : PlayerCollider,
  drop : DroppedItem,
  pos : Array[Double],
  cells : Map[DropCell, Array[Int]],
  kept : Array[DroppedItem],
) -> Unit {
  let cell = DropCell::{
    x: drop.x.floor().to_int(),
    y: drop.y.floor().to_int(),
    z: drop.z.floor().to_int(),
    name: drop.stack.target.name(),
  }
  let limit = drop.stack.stack_limit()
  let mut left = drop.stack.count
  for x in (cell.x - 1)..=(cell.x + 1) {
    for z in (cell.z - 1)..=(cell.z + 1) {
      guard cells.get({ ..cell, x, z, }) is Some(indices) else { continue }
      for i = indices.length() - 1; i >= 0; i = i - 1 {
        let index = indices[i]
        let other = kept[index]
        let dx = other.x - drop.x
        let dz = other.z - drop.z
        guard other.y == drop.y && dx * dx + dz * dz <= 1.0 &&
          other.stack.can_merge(drop.stack) && self.drop_across_clear(pos, dx, dz) else { continue }
        let moved = left.min(limit - other.stack.count)
        let count = other.stack.count + moved
        kept[index] = { ..other, stack: { ..other.stack, count, }, }
        if count == limit {
          ignore(indices.remove(i))
        }
        left -= moved
        if left == 0 {
          return
        }
      }
    }
  }
  cells.get_or_init(cell, () => []).push(kept.length())
  if left == drop.stack.count {
    kept.push(drop)
  } else {
    kept.push({ ..drop, stack: { ..drop.stack, count: left, }, })
  }
}

///|
pub fn PlayerRuntime::tick_dropped_items(
  self : PlayerRuntime,
  drops : Array[DroppedItem],
  delta : Double,
  on_pickup : () -> Unit,
  merge~ : Bool,
) -> Array[DroppedItem] {
  let collider = PlayerCollider::{
    chunk_map: self.chunk_map,
    size: self.chunk_size,
    entity_height: DROP_SIZE,
    entity_radius: DROP_SIZE * 0.5,
  }
  let cells = if merge && drops.length() > 1 { Some(Map([])) } else { None }
  let kept = []
  for drop in drops {
    // Columns stream as a unit. Never mistake an evicted floor for empty space
    // or request distant terrain just to simulate a drop.
    let column = @level.BlockAddress::new(
      self.chunk_size,
      drop.x.floor().to_int(),
      self.world_min_y,
      drop.z.floor().to_int(),
    )
    guard self.chunk_map.contains(column.chunk_key()) else {
      kept.push(drop)
      continue
    }
    let start = [drop.x, drop.y, drop.z]
    guard collider.clear_drop(start, column, self.world_min_y) is Some(pos) else {
      kept.push(drop)
      continue
    }
    let horizontal = drop.move_horizontal(collider, column, pos, delta)
    let vy = (drop.velocity_y - GRAVITY * delta).max(-TERMINAL_VELOCITY)
    let (y, hit) = collider.move_axis(horizontal, 1, vy * delta)
    guard y >= self.world_min_y.to_double() else { continue }
    let grounded = vy < 0.0 && hit is Some(_)
    let next : DroppedItem = {
      ..drop,
      x: horizontal[0],
      y,
      z: horizontal[2],
      throw_yaw: if grounded { None } else { drop.throw_yaw },
      velocity_y: if hit is Some(_) { 0.0 } else { vy },
      pickup_delay: (drop.pickup_delay - delta).max(0.0),
    }
    let remaining = if next.pickup_delay == 0.0 && next.within_reach(self, collider) {
      guard self.pick_up(next.stack, on_pickup) is Some(stack) else { continue }
      { ..next, stack, }
    } else {
      next
    }
    // Require a stationary step on real support, not a ceiling hit, landing
    // or push out of a newly placed block. A loaded one-block margin at both
    // ends covers the sweep and the neighbours that shape panes and fences.
    if cells is Some(open) && grounded && drop.velocity_y == 0.0 &&
      drop.throw_yaw is None && drop.pickup_delay == 0.0 &&
      next.x == drop.x && next.y == drop.y && next.z == drop.z &&
      remaining.stack.count < remaining.stack.stack_limit() &&
      collider.drop_path_loaded(
        column, start, drop.x, drop.z, radius=collider.entity_radius + 1.0,
      ) && collider.drop_floor_is_local(column, start) {
      collider.merge_drop(remaining, start, open, kept)
    } else {
      kept.push(remaining)
    }
  }
  kept
}
