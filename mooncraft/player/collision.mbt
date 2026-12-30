///|
/// Collision queries share the same world and body dimensions for a move.
priv struct PlayerCollider {
  chunk_map : @hashmap.HashMap[String, Array[UInt32]]
  size : Int32
  entity_height : Double
  entity_radius : Double
}

///|
fn PlayerRuntime::collider(
  self : PlayerRuntime,
  height~ : Double = self.body_height(),
) -> PlayerCollider {
  {
    chunk_map: self.chunk_map,
    size: self.chunk_size,
    entity_height: height,
    entity_radius: self.entity_radius,
  }
}

///|
/// Ground contact tolerance in blocks.
const GROUND_PROBE_TOLERANCE : Double = 0.05

///|
fn PlayerCollider::block_boxes_at(
  self : PlayerCollider,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Array[@shape.Box] {
  guard @level.get_block_id(self.chunk_map, self.size, wx, wy, wz) is Some(id) &&
    id != @schema.AIR_ID && @block.lookup_by_internal_id(id) is Some(block) else {
    []
  }
  @level.bounds_at(block, self.chunk_map, self.size, wx, wy, wz).collision_boxes()
}

///|
/// Recover exact grid contact when subtracting an extent would round back
/// into the adjacent cell (e.g. 2.3 - 0.3). Do not erase small real overlaps.
fn body_edge(origin : Double, offset : Double) -> Double {
  let edge = origin + offset
  let grid = edge.round()
  if origin == grid - offset {
    grid
  } else {
    edge
  }
}

///|
fn PlayerCollider::span(
  self : PlayerCollider,
  pos : Array[Double],
  axis : Int32,
) -> (Double, Double) {
  if axis == 1 {
    (pos[1], body_edge(pos[1], self.entity_height))
  } else {
    (
      body_edge(pos[axis], -self.entity_radius),
      body_edge(pos[axis], self.entity_radius),
    )
  }
}

///|
priv struct SweepHit {
  face : Double
  time : Double
  corner : Bool
}

///|
/// A face with positive overlap takes precedence over the corner of the
/// adjacent block at the same time, so wall seams do not interrupt sliding.
fn SweepHit::precedes(self : SweepHit, other : SweepHit) -> Bool {
  self.time < other.time ||
  (self.time == other.time && !self.corner && other.corner)
}

///|
type CollisionQuery = (PlayerCollider, Int32, Int32, Int32) -> Array[@shape.Box]

///|
/// Sweep the leading face through successive block layers. The other horizontal
/// coordinate must overlap at the instant of contact, not at either endpoint.
fn PlayerCollider::first_face(
  self : PlayerCollider,
  pos : Array[Double],
  axis : Int32,
  start : Double,
  delta : Double,
  lateral : Double,
  query~ : CollisionQuery = PlayerCollider::block_boxes_at,
) -> SweepHit? {
  let (u, v) = if axis == 1 { (0, 2) } else { (1, 2 - axis) }
  let (u_min, u_max) = self.span(pos, u)
  let (v_min, v_max) = self.span(pos, v)
  let min_v = (v_min + lateral.min(0.0)).floor().to_int()
  let max_v = (v_max + lateral.max(0.0)).ceil().to_int()
  let positive = delta > 0.0
  let step = if positive { 1 } else { -1 }
  fn layer_at(coord : Double) -> Int32 {
    if positive {
      coord.floor().to_int()
    } else {
      coord.ceil().to_int() - 1
    }
  }
  let first = layer_at(start)
  let end = start + delta
  let last = layer_at(end)
  for i in 0..<=(last - first).abs() {
    let layer = first + i * step
    // Partial blocks in the same layer can present different face depths.
    let mut nearest : SweepHit? = None
    for bu in u_min.floor().to_int()..<u_max.ceil().to_int() {
      for bv in min_v..<max_v {
        let boxes = match axis {
          0 => query(self, layer, bu, bv)
          1 => query(self, bu, layer, bv)
          _ => query(self, bv, bu, layer)
        }
        for box in boxes {
          if bu.to_double() + box.max[u].to_double() <= u_min ||
            bu.to_double() + box.min[u].to_double() >= u_max {
            continue
          }
          let face = layer.to_double() +
            (if positive { box.min[axis] } else { box.max[axis] }).to_double()
          let time = if face == end { 1.0 } else { (face - start) / delta }
          guard time >= 0.0 && time <= 1.0 else { continue }
          let lo = bv.to_double() + box.min[v].to_double()
          let hi = bv.to_double() + box.max[v].to_double()
          let corner = if lateral == 0.0 {
            guard v_max > lo && v_min < hi else { continue }
            false
          } else {
            let a = (lo - v_max) / lateral
            let b = (hi - v_min) / lateral
            guard time >= a.min(b) && time < a.max(b) else { continue }
            time == a.min(b)
          }
          let hit = SweepHit::{ face, time, corner, }
          if nearest is Some(best) && !hit.precedes(best) {
            continue
          }
          nearest = Some(hit)
        }
      }
    }
    if nearest is Some(_) {
      return nearest
    }
  }
  None
}

///|
/// Only the band above a crouched body is new space. Touching the ceiling
/// at full height is clear; touching it at the start prevents expansion.
fn PlayerCollider::blocks_standing(
  self : PlayerCollider,
  pos : Array[Double],
  crouched_height : Double,
) -> Bool {
  let start = body_edge(pos[1], crouched_height)
  let (_, head) = self.span(pos, 1)
  head > start && self.first_face(pos, 1, start, head - start, 0.0) is Some(hit) &&
  hit.face < head
}

///|
fn PlayerCollider::ground_contact(
  self : PlayerCollider,
  pos : Array[Double],
  depth~ : Double = GROUND_PROBE_TOLERANCE,
) -> SweepHit? {
  // Derive the sweep from its endpoints so an exact half-step is in range
  // even when adding the contact tolerance rounded the start upward.
  let start = pos[1] + GROUND_PROBE_TOLERANCE
  let end = pos[1] - depth
  self.first_face(pos, 1, start, end - start, 0.0)
}

///|
fn PlayerCollider::move_axis(
  self : PlayerCollider,
  pos : Array[Double],
  axis : Int32,
  delta : Double,
  lateral~ : Double = 0.0,
  query~ : CollisionQuery = PlayerCollider::block_boxes_at,
) -> (Double, SweepHit?) {
  guard delta != 0.0 else { (pos[axis], None) }
  let (lo, hi) = self.span(pos, axis)
  let start = if delta > 0.0 { hi } else { lo }
  let hit = self.first_face(pos, axis, start, delta, lateral, query~)
  guard hit is Some(contact) else { (pos[axis] + delta, None) }
  let eps = 0.0001
  let target = pos[axis] + (contact.face - start)
  let next = if axis == 1 && delta > 0.0 && contact.face == start + delta {
    // An exact fit above a half-step must not leave the feet below its lip.
    pos[axis] + delta
  } else if delta > 0.0 {
    (target - eps).max(pos[axis])
  } else if axis == 1 {
    // Feet are the Y origin. A clearance offset here would shorten every fall.
    contact.face
  } else {
    (target + eps).min(pos[axis])
  }
  (next, hit)
}

///|
fn PlayerCollider::move_horizontal(
  self : PlayerCollider,
  pos : Array[Double],
  dx : Double,
  dz : Double,
  query~ : CollisionQuery = PlayerCollider::block_boxes_at,
) -> Array[Double] {
  let (x, hit_x) = self.move_axis(pos, 0, dx, lateral=dz, query~)
  let (z, hit_z) = self.move_axis(pos, 2, dz, lateral=dx, query~)
  let y = pos[1]
  guard dx != 0.0 && dz != 0.0 else { [x, y, z] }
  let (slide_axis, t) = match (hit_x, hit_z) {
    (None, None) => return [x, y, z]
    (Some(a), Some(b)) if a.time == b.time && !a.corner && !b.corner =>
      return [x, y, z]
    (Some(a), Some(b)) if b.precedes(a) => (0, b.time)
    (Some(a), _) => (2, a.time)
    (None, Some(b)) => (0, b.time)
  }
  // After the first hit only the tangential part of the remaining step survives.
  if slide_axis == 2 {
    let at_hit = [x, y, pos[2] + dz * t]
    let (slide, _) = self.move_axis(at_hit, 2, dz * (1.0 - t), query~)
    [x, y, slide]
  } else {
    let at_hit = [pos[0] + dx * t, y, z]
    let (slide, _) = self.move_axis(at_hit, 0, dx * (1.0 - t), query~)
    [slide, y, z]
  }
}

///|
const STEP_HEIGHT : Double = 0.5

///|
/// Sweep up, across and back down. Keep the ordinary slide unless the raised
/// path makes more progress and lands on an actual higher surface.
fn PlayerCollider::step_up(
  self : PlayerCollider,
  pos : Array[Double],
  dx : Double,
  dz : Double,
  flat : Array[Double],
) -> Array[Double]? {
  let (raised_y, _) = self.move_axis(pos, 1, STEP_HEIGHT)
  guard raised_y > pos[1] else { return None }
  let over = self.move_horizontal([pos[0], raised_y, pos[2]], dx, dz)
  guard (over[0] - flat[0]) * dx + (over[2] - flat[2]) * dz > 0.0 else {
    return None
  }
  let (feet, hit) = self.move_axis(over, 1, pos[1] - raised_y)
  guard hit is Some(_) && feet > pos[1] else { return None }
  Some([over[0], feet, over[2]])
}

///|
/// A short step down must finish on its supporting face. Otherwise the next
/// frame would begin in free fall and could carry the player over a second lip.
fn PlayerCollider::ground_step(
  self : PlayerCollider,
  pos : Array[Double],
  dx : Double,
  dz : Double,
) -> Array[Double]? {
  let next = self.move_horizontal(pos, dx, dz)
  if (next[0] != pos[0] + dx || next[2] != pos[2] + dz) &&
    self.step_up(pos, dx, dz, next) is Some(raised) {
    return Some(raised)
  }
  guard self.ground_contact(next, depth=STEP_HEIGHT) is Some(hit) else {
    return None
  }
  Some([next[0], next[1].min(hit.face), next[2]])
}

///|
/// A sprint can cross several risers in one frame. Once the footing ends,
/// sweep the remaining distance without granting any more steps in midair.
fn PlayerCollider::walk_horizontal(
  self : PlayerCollider,
  pos : Array[Double],
  dx : Double,
  dz : Double,
) -> Array[Double] {
  let count = (dx.abs().max(dz.abs()) / STEP_HEIGHT).ceil().to_int()
  let n = count.to_double()
  for i = 0, start = pos; i < count; {
    guard self.ground_step(start, dx / n, dz / n) is Some(next) else {
      let remaining = (count - i).to_double() / n
      return self.move_horizontal(start, dx * remaining, dz * remaining)
    }
    continue i + 1, next
  } nobreak {
    start
  }
}

///|
fn PlayerCollider::sneak_horizontal(
  self : PlayerCollider,
  pos : Array[Double],
  dx : Double,
  dz : Double,
) -> Array[Double] {
  guard dx != 0.0 || dz != 0.0 else { return pos }
  if self.ground_step(pos, dx, dz) is Some(next) {
    return next
  }
  guard dx != 0.0 && dz != 0.0 else { return pos }
  // Re-sweep each tangent from the original position. Splicing coordinates
  // from a diagonal sweep could cross a wall that the original path missed.
  let along_x = self.ground_step(pos, dx, 0.0)
  let along_z = self.ground_step(pos, 0.0, dz)
  match (along_x, along_z) {
    (Some(x), Some(z)) =>
      if (x[0] - pos[0]).abs() >= (z[2] - pos[2]).abs() { x } else { z }
    (Some(next), _) | (_, Some(next)) => next
    (None, None) => pos
  }
}
