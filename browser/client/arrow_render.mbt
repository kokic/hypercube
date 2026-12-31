///|
/// Model dimensions are in sixteenths; +Z points along the shot.
/// The tip (not the shaft centre) is the flying arrow's origin.
fn ItemMeshBuilder::archery_box(
  self : ItemMeshBuilder,
  lo : @shape.Vertex,
  hi : @shape.Vertex,
  tint : @util.Rgba,
) -> Unit {
  let layer = @block.render_registry.get_by_name("white_wool").unwrap().faces.pos_y
  fn point(p : @shape.Vertex) -> @shape.Vertex {
    let (x, y, z) = p
    (0.5F + x / 16.0F, 0.5F + y / 16.0F, 0.5F + z / 16.0F)
  }

  let custom_box = Some((point(lo), point(hi)))
  for face in @shape.faces {
    let (a, b, c, d) = face.corners_at(0, 0, 0, custom_box~)
    self.quad(a, b, c, d, face.name, layer, _ => (0.5F, 0.5F), tint~)
  }
}

///|
const ARROW_LENGTH : Double = 12.0

///|
let arrow_mesh : HeldMesh = {
  let mesh = ItemMeshBuilder::new()
  let tail = Float::from_double(-ARROW_LENGTH)
  let shaft = (0.84F, 0.52F, 0.23F, 1.0F)
  let steel = (0.68F, 0.79F, 0.90F, 1.0F)
  let feather = (0.12F, 0.90F, 0.88F, 1.0F)
  mesh.archery_box((-0.34F, -0.34F, tail), (0.34F, 0.34F, -2.1F), shaft)
  mesh.archery_box((-0.77F, -0.77F, -2.1F), (0.77F, 0.77F, -1), steel)
  mesh.archery_box((-0.43F, -0.43F, -1), (0.43F, 0.43F, 0), steel)
  let end = tail + 0.4F
  mesh.archery_box((-1.25F, -0.17F, end), (1.25F, 0.17F, tail + 3), feather)
  mesh.archery_box((-0.17F, -1.25F, end), (0.17F, 1.25F, tail + 3), feather)
  { model: BlockModel, mesh: mesh.finish(), shader: "world", blend: false }
}

///|
let shortbow_mesh : HeldMesh = {
  let mesh = ItemMeshBuilder::new()
  let wood = (0.81F, 0.43F, 0.16F, 1.0F)
  let leather = (0.38F, 0.17F, 0.09F, 1.0F)
  let brass = (1.0F, 0.77F, 0.29F, 1.0F)
  mesh.archery_box((-0.58F, -4, -0.7F), (0.58F, 4, 0.7F), wood)
  mesh.archery_box((-0.65F, -3.7F, -0.8F), (0.65F, -0.5F, 0.8F), leather)
  for side in [-1.0F, 1.0F] {
    let mid = side * 5.2F
    let end = side * 7.5F
    let tip = side * 9.0F
    mesh.archery_box(
      (-0.54F, mid - 1.4F, -1.4F), (0.54F, mid + 1.4F, -0.1F), wood,
    )
    mesh.archery_box(
      (-0.46F, end - 1.2F, -2.4F), (0.46F, end + 1.2F, -1.1F), wood,
    )
    mesh.archery_box(
      (-0.4F, tip - 0.6F, -3.4F), (0.4F, tip + 0.6F, -2.1F), brass,
    )
  }
  { model: BlockModel, mesh: mesh.finish(), shader: "world", blend: false }
}

///|
let bowstring_mesh : HeldMesh = {
  let mesh = ItemMeshBuilder::new()
  mesh.archery_box(
    (-0.11F, -0.5F, -0.11F), (0.11F, 0.5F, 0.11F), (1.0F, 0.95F, 0.80F, 1.0F),
  )
  { model: BlockModel, mesh: mesh.finish(), shader: "world", blend: false }
}

///|
const BOW_REST_X : Double = 1.0

///|
fn bow_draw_length(charge : Double) -> Double {
  3.0 + 4.5 * charge
}

///|
fn draw_shortbow(
  model : @ffi.Float32Array,
  charge : Double?,
  draw : (HeldMesh, @ffi.Float32Array) -> Unit,
) -> Unit {
  draw(shortbow_mesh, model)
  let depth = bow_draw_length(charge.unwrap_or(0.0))
  let rest = if charge is Some(_) { BOW_REST_X } else { 0.0 }
  // Map each unit string's Y axis from its lower to its upper endpoint.
  // Both halves meet at the nock, just to the side of the grip.
  for side in [-1.0, 1.0] {
    let line = @camera.mat4_create()
    let m = line.values()
    m[4] = -side * rest
    m[5] = 9.0
    m[6] = side * (depth - 3.0)
    m[12] = rest * 0.5 / 16.0
    m[13] = side * 4.5 / 16.0
    m[14] = -0.5 * (depth + 3.0) / 16.0
    draw(bowstring_mesh, @camera.mat4_mul(line, model, line))
  }
  if charge is Some(_) {
    let arrow = @camera.mat4_create()
    let m = arrow.values()
    m[12] = rest / 16.0
    m[14] = (ARROW_LENGTH - depth) / 16.0
    draw(arrow_mesh, @camera.mat4_mul(arrow, model, arrow))
  }
}

///|
fn GameRuntime::render_arrows(
  self : GameRuntime,
  camera : @camera.Camera,
  fog_far : Double,
  sample_light : (Double, Double, Double) -> Float,
  draw : (HeldMesh, @ffi.Float32Array, Float, Double) -> Unit,
) -> Unit {
  for arrow in self.arrows {
    let p = arrow.position
    let dx = p[0] - camera.position[0]
    let dy = p[1] - camera.position[1]
    let dz = p[2] - camera.position[2]
    let distance_squared = dx * dx + dy * dy + dz * dz
    // The tip starts at eye level. Let the fletching clear the first-person
    // near plane rather than briefly filling the view from inside the shaft.
    if distance_squared >= fog_far * fog_far ||
      (self.perspective is FirstPerson && distance_squared < 1.0) {
      continue
    }
    let v = arrow.velocity
    let yaw = @math.atan2(v[0], v[2])
    let pitch = @math.atan2(-v[1], (v[0] * v[0] + v[2] * v[2]).sqrt())
    let model = item_mount([p[0], p[1], p[2]], yaw, pitch, 1.0)
    draw(arrow_mesh, model, sample_light(p[0], p[1], p[2]), distance_squared)
  }
}
