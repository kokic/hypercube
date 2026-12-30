///|
let bobber_mesh : HeldMesh = {
  let mesh = ItemMeshBuilder::new()
  let layer = @block.render_registry.get_by_name("white_wool").unwrap().faces.pos_y
  // Each band is centred on the stem. The cream/red seam is the model pivot.
  fn band(radius : Float, bottom : Float, top : Float, tint : @util.Rgba) -> Unit {
    let lo = 0.5F - radius
    let hi = 0.5F + radius
    let custom_box = Some(((lo, bottom, lo), (hi, top, hi)))
    for face in @shape.faces {
      let (a, b, c, d) = face.corners_at(0, 0, 0, custom_box~)
      mesh.quad(a, b, c, d, face.name, layer, _ => (0.5F, 0.5F), tint~)
    }
  }

  let charcoal = (0.14F, 0.16F, 0.21F, 1.0F)
  band(0.04F, 0.32F, 0.41F, charcoal)
  band(0.11F, 0.41F, 0.50F, (1.0F, 0.97F, 0.83F, 1.0F))
  band(0.11F, 0.50F, 0.58F, (1.0F, 0.20F, 0.08F, 1.0F))
  band(0.025F, 0.58F, 0.62F, charcoal)
  band(0.045F, 0.62F, 0.68F, (1.0F, 0.80F, 0.10F, 1.0F))
  { model: BlockModel, mesh: mesh.finish(), shader: "world", blend: false }
}

///|
fn Bobber::render(
  self : Bobber,
  camera : @camera.Camera,
  sample_light : (Double, Double, Double) -> Float,
  draw : (HeldMesh, @ffi.Float32Array, Float, Double) -> Unit,
) -> Unit {
  let dx = self.x - camera.position[0]
  let dy = self.y - camera.position[1]
  let dz = self.z - camera.position[2]
  let pitch = if self.biting { @math.PI / 4.0 } else { 0.0 }
  let model = @camera.mat4_from_trs(
    @camera.mat4_create(),
    [self.x, self.y, self.z],
    @camera.quat_from_yaw_pitch([0.0, 0.0, 0.0, 1.0], 0.0, pitch),
    [1.0, 1.0, 1.0],
  )
  let light = sample_light(self.x, self.y, self.z)
  draw(bobber_mesh, model, light, dx * dx + dy * dy + dz * dz)
}
