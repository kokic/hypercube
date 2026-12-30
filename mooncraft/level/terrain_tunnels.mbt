///|
const TUNNEL_GRID : Int32 = 6

///|
priv enum TunnelKind {
  Spaghetti
  Noodle
}

///|
/// A radius above sqrt(3) includes the eight block centers of every unit
/// cube touched by the centerline, even where it crosses a lattice corner.
fn TunnelKind::radius(self : TunnelKind) -> Double {
  match self {
    Spaghetti => 2.0
    Noodle => 1.75
  }
}

///|
priv struct TunnelVertex {
  point : @util.Vec3[Double]
  a : Double
  b : Double
}

///|
fn TunnelKind::vertex(
  self : TunnelKind,
  noise : TerrainNoiseRouter,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> TunnelVertex {
  // Tunnel geometry stays in block space in both world sizes.
  let x = wx.to_double()
  let y = wy.to_double()
  let z = wz.to_double()
  let point = @util.Vec3::new(x, y, z)
  match self {
    Spaghetti => {
      point,
      a: noise.cave_spaghetti_a.gen3d(
        (x + 313.0) * 0.052, y * 0.061, (z - 719.0) * 0.052,
      ),
      b: noise.cave_spaghetti_b.gen3d(
        (x - 197.0) * 0.052, y * 0.061, (z + 433.0) * 0.052,
      ),
    }
    Noodle => {
      point,
      a: noise.cave_noodle_a.gen3d(
        (x - 991.0) * 0.084, y * 0.045, (z + 557.0) * 0.084,
      ),
      b: noise.cave_noodle_b.gen3d(
        (x + 149.0) * 0.084, y * 0.045, (z - 263.0) * 0.084,
      ),
    }
  }
}

///|
/// The common zero of the two affine fields on a face has barycentric
/// weights proportional to the three signed areas in noise space.
fn tunnel_face_crossing(
  p : TunnelVertex,
  q : TunnelVertex,
  r : TunnelVertex,
) -> @util.Vec3[Double]? {
  let u = q.a * r.b - q.b * r.a
  let v = r.a * p.b - r.b * p.a
  let w = p.a * q.b - p.b * q.a
  guard (u >= 0.0 && v >= 0.0 && w >= 0.0) ||
    (u <= 0.0 && v <= 0.0 && w <= 0.0) else { None }
  let area = u + v + w
  guard area != 0.0 else { None }
  let pq = (q.point - p.point).scale(v / area)
  let pr = (r.point - p.point).scale(w / area)
  Some(p.point + pq + pr)
}

///|
priv struct TunnelSegment {
  start : @util.Vec3[Double]
  end : @util.Vec3[Double]
  radius : Double
}

///|
/// One generation batch owns the cache. Neither loaded chunks nor the order
/// in which columns are requested participate in the geometric decisions.
priv struct TunnelField {
  world : World
  roofs : Map[(Int32, Int32), Int32]
  cells : Map[(Int32, Int32), Array[TunnelSegment]]
}

///|
fn TunnelField::new(world : World) -> TunnelField {
  { world, roofs: Map([]), cells: Map([]) }
}

///|
fn TunnelField::roof(self : TunnelField, x : Int32, z : Int32) -> Int32 {
  let key = (x, z)
  if self.roofs.get(key) is Some(top) {
    return top
  }
  let top = tunnel_roof_at(self.world, terrain_column(self.world, x, z))
  self.roofs[key] = top
  top
}

///|
/// Accept or reject the whole capsule, never individual slices on a slope.
/// The enclosing box is conservative even when the bore crosses a wet bank.
fn TunnelField::allows(self : TunnelField, bore : TunnelSegment) -> Bool {
  let a = bore.start
  let b = bore.end
  let r = bore.radius
  guard a.y.min(b.y) - r >= (self.world.min_y() + 5).to_double() else { false }
  let middle = (a + b).scale(0.5)
  guard in_cave_region(
    self.world,
    self.world.terrain_field_x(middle.x.round().to_int()),
    self.world.terrain_field_y(middle.y.round().to_int()),
    self.world.terrain_field_z(middle.z.round().to_int()),
  ) else { false }
  let top = (a.y.max(b.y) + r).floor().to_int()
  let min_x = (a.x.min(b.x) - r).ceil().to_int()
  let max_x = (a.x.max(b.x) + r).floor().to_int()
  let min_z = (a.z.min(b.z) - r).ceil().to_int()
  let max_z = (a.z.max(b.z) + r).floor().to_int()
  for x in min_x..=max_x {
    for z in min_z..=max_z {
      guard self.roof(x, z) >= top else { return false }
    }
  }
  true
}

///|
fn TunnelField::trace(
  self : TunnelField,
  segments : Array[TunnelSegment],
  radius : Double,
  p : TunnelVertex,
  q : TunnelVertex,
  r : TunnelVertex,
  s : TunnelVertex,
) -> Unit {
  for face = 0, first = None {
    let hit = match face {
      0 => tunnel_face_crossing(p, q, r)
      1 => tunnel_face_crossing(p, q, s)
      2 => tunnel_face_crossing(p, r, s)
      3 => tunnel_face_crossing(q, r, s)
      _ => break
    }
    guard hit is Some(end) else { continue face + 1, first }
    guard first is Some(start) else { continue face + 1, hit }
    let delta = end - start
    guard delta.dot(delta) > 0.0 else { continue face + 1, first }
    let bore = TunnelSegment::{ start, end, radius }
    if self.allows(bore) {
      segments.push(bore)
    }
    break
  }
}

///|
fn TunnelField::segments(
  self : TunnelField,
  cx : Int32,
  cz : Int32,
) -> Array[TunnelSegment] {
  let key = (cx, cz)
  if self.cells.get(key) is Some(existing) {
    return existing
  }
  let segments = []
  let x = cx * TUNNEL_GRID
  let z = cz * TUNNEL_GRID
  let right = x + TUNNEL_GRID
  let back = z + TUNNEL_GRID
  let base = @util.floor_div(self.world.min_y() + 5, TUNNEL_GRID) * TUNNEL_GRID
  let noise = self.world.terrain_noise
  for kind in [Spaghetti, Noodle] {
    let radius = kind.radius()
    let a = kind.vertex(noise, x, base, z)
    let b = kind.vertex(noise, right, base, z)
    let c = kind.vertex(noise, x, base, back)
    let d = kind.vertex(noise, right, base, back)
    for y = base, p = a, q = b, r = c, s = d {
      guard y < self.world.max_y() else { break }
      let next = y + TUNNEL_GRID
      let u = kind.vertex(noise, x, next, z)
      let v = kind.vertex(noise, right, next, z)
      let w = kind.vertex(noise, x, next, back)
      let t = kind.vertex(noise, right, next, back)
      // All six tetrahedra use the low-to-high body diagonal. Adjacent
      // cells therefore triangulate their common face in the same order.
      self.trace(segments, radius, p, q, s, t)
      self.trace(segments, radius, p, r, s, t)
      self.trace(segments, radius, p, q, v, t)
      self.trace(segments, radius, p, u, v, t)
      self.trace(segments, radius, p, r, w, t)
      self.trace(segments, radius, p, u, w, t)
      continue next, u, v, w, t
    }
  }
  self.cells[key] = segments
  segments
}

///|
fn TunnelSegment::carve(
  self : TunnelSegment,
  column : TerrainColumn,
  min_y : Int32,
  densities : Array[Double],
) -> Unit {
  let a = self.start
  let b = self.end
  let r = self.radius
  let x = column.wx.to_double()
  let z = column.wz.to_double()
  guard x >= a.x.min(b.x) - r && x <= a.x.max(b.x) + r &&
    z >= a.z.min(b.z) - r && z <= a.z.max(b.z) + r else { return }
  let axis = b - a
  let length_squared = axis.dot(axis)
  let bottom = (a.y.min(b.y) - r).ceil().to_int()
  let top = (a.y.max(b.y) + r).floor().to_int()
  for y in bottom..=top {
    let offset = @util.Vec3::new(x, y.to_double(), z) - a
    let t = @util.clamp01(offset.dot(axis) / length_squared)
    let radial = offset - axis.scale(t)
    if radial.dot(radial) <= r * r {
      densities[y - min_y] = -1.0
    }
  }
}

///|
fn TunnelField::carve(
  self : TunnelField,
  column : TerrainColumn,
  densities : Array[Double],
) -> Unit {
  let reach = Spaghetti.radius().max(Noodle.radius()).ceil().to_int()
  // Include capsules tangent to the low boundary of a grid cell as well.
  let x0 = @util.floor_div(column.wx - reach - 1, TUNNEL_GRID)
  let x1 = @util.floor_div(column.wx + reach, TUNNEL_GRID)
  let z0 = @util.floor_div(column.wz - reach - 1, TUNNEL_GRID)
  let z1 = @util.floor_div(column.wz + reach, TUNNEL_GRID)
  for cx in x0..=x1 {
    for cz in z0..=z1 {
      for segment in self.segments(cx, cz) {
        segment.carve(column, self.world.min_y(), densities)
      }
    }
  }
}
