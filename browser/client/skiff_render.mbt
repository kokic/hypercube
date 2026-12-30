///|
const SKIFF_BOW_HEIGHT : Double = 0.5

///|
let skiff_mesh : HeldMesh = {
  let mesh = ItemMeshBuilder::new()
  let oak = @block.render_registry.get_by_name("oak_planks").unwrap().faces.pos_y
  let timber = (1.0F, 1.0F, 1.0F, 1.0F)
  let trim = (0.66F, 0.52F, 0.42F, 1.0F)
  let floor = (0.80F, 0.74F, 0.66F, 1.0F)
  // Sixteenths from the waterline, bow towards +Z. ItemMeshBuilder centres
  // the mesh on the middle of a unit cell rather than its lower corner.
  fn point(x : Float, y : Float, z : Float) -> @shape.Vertex {
    (0.5F + x / 16.0F, 0.5F + y / 16.0F, 0.5F + z / 16.0F)
  }

  fn plank(
    left : Float,
    right : Float,
    aft : Float,
    fore : Float,
    bottom : Float,
    top : Float,
    tint : @util.Rgba,
  ) -> Unit {
    let lo = point(left, bottom, aft)
    let hi = point(right, top, fore)
    let (x0, _, z0) = lo
    let (x1, _, z1) = hi
    let length = z1 - z0
    for face in @shape.faces {
      let (a, b, c, d) = face.corners_at(0, 0, 0, custom_box=Some((lo, hi)))
      fn uv(vertex : @shape.Vertex) -> (Float, Float) {
        let (x, y, z) = vertex
        let across = x - x0
        let along = (z - z0) / length.max(1.0F)
        match face.name {
          PosX | NegX => (along, 1.0F - y)
          PosZ | NegZ => (across, 1.0F - y)
          PosY | NegY =>
            if length > x1 - x0 { (along, across) } else { (across, along) }
        }
      }

      mesh.quad(a, b, c, d, face.name, oak, uv, tint~)
    }
  }

  // A dry floor, inset transom and stepped bow. The widest section ends
  // before the prow so even the rail corners stay inside the turning circle.
  plank(-7, 7, -12, 7, -2.5, 1, floor)
  plank(-5, 5, 7, 14, -2.5, 1, floor)
  plank(-7, 7, -15, -12, -2.5, 5, timber)
  plank(-7, 7, -15, -12, 5, 6, trim)
  for side in [-1.0F, 1.0F] {
    let outer = 8.0F * side
    let inner = 6.0F * side
    plank(outer - 1, outer + 1, -14, 9, -2.5, 5, timber)
    plank(outer - 1, outer + 1, -14, 9, 5, 6, trim)
    plank(inner - 1, inner + 1, 7, 15, -2.5, 6, timber)
    plank(inner - 1, inner + 1, 7, 15, 6, 7, trim)
  }
  plank(-5, 5, 14, 17, -2.5, 6, timber)
  let bow = Float::from_double(SKIFF_BOW_HEIGHT * 16.0)
  plank(-5, 5, 14, 17, 6, bow, trim)
  let seat = Float::from_double(@player.SKIFF_SEAT * 16.0)
  plank(-7, 7, -5, -1, seat - 1.5, seat, timber)
  { model: BlockModel, mesh: mesh.finish(), shader: "world", blend: false }
}

///|
fn GameRuntime::render_skiff(
  self : GameRuntime,
  camera : @camera.Camera,
  sample_light : (Double, Double, Double) -> Float,
  draw : (HeldMesh, @ffi.Float32Array, Float, Double) -> Unit,
) -> Unit {
  let player = self.player_runtime
  guard player.is_boating() else { return }
  let pos = player.position()
  let yaw = @math.PI * 0.5 - player.yaw()
  let model = @camera.mat4_from_trs(
    @camera.mat4_create(),
    pos,
    @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], yaw, 0.0),
    [1.0, 1.0, 1.0],
  )
  let light = sample_light(pos[0], pos[1] + @player.SKIFF_SEAT, pos[2])
  let dx = pos[0] - camera.position[0]
  let dy = pos[1] - camera.position[1]
  let dz = pos[2] - camera.position[2]
  draw(skiff_mesh, model, light, dx * dx + dy * dy + dz * dz)
}
