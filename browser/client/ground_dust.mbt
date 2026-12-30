///|
fn GameRuntime::debris_shader(
  self : GameRuntime,
  block : @block.Block,
  x : Int32,
  z : Int32,
) -> (Int32) -> Int32 {
  let (r, g, b, _) = match block.material {
    TintedLeaf =>
      @genus.OakLeaves::tint_for_sample(self.world.climate_sample(x, z))
    _ => block.material.tint()
  }
  let light = Sunlight::at(self.world.day_ticks()).intensity.max(
    @util.light_level_scale(block.luminance),
  )
  fn channel(value : Int32, tint : Float) -> Int32 {
    tint_byte(Float::from_int(value & 255) / 255.0 * tint * light)
  }
  texel => {
    (channel(texel >> 16, r) << 16) |
    (channel(texel >> 8, g) << 8) |
    channel(texel, b)
  }
}

///|
fn GameRuntime::ground_chip_emitter(
  self : GameRuntime,
  block : @block.Block,
  x : Double,
  y : Double,
  z : Double,
) -> ((Double, Double, Double, Double) -> Unit)? {
  guard block.faces.pos_y is Some(name) &&
    self.debris_palettes.get(name) is Some(colors) else {
    return None
  }
  let shade = self.debris_shader(block, x.floor().to_int(), z.floor().to_int())
  Some((vx, lift, vz, size) => {
    let gravity = 14.0
    emit_particle(
      x,
      y + size * 0.5,
      z,
      vx,
      lift,
      vz,
      gravity,
      2.0 * lift / gravity,
      size,
      shade(colors[debris_random.int(limit=colors.length())]),
    )
  })
}

///|
fn GameRuntime::emit_ground_dust(
  self : GameRuntime,
  dust : @player.GroundDust,
) -> Unit {
  let { block_id, x, y, z } = dust.contact
  guard @block.lookup_by_internal_id(block_id) is Some(block) &&
    self.ground_chip_emitter(block, x, y, z) is Some(chip) else {
    return
  }
  match dust.kind {
    Stride(dx, dz) =>
      for side in [-1.0, 1.0] {
        let kick = 0.7 + 1.3 * debris_random.double()
        let spread = side * (0.35 + 0.85 * debris_random.double())
        chip(
          -dx * kick - dz * spread,
          0.95 + 0.85 * debris_random.double(),
          -dz * kick + dx * spread,
          0.035 + 0.045 * debris_random.double(),
        )
      }
    Impact(speed) => {
      let power = (speed / 22.0).min(1.0)
      let count = 5 + (power * 19.0).to_int()
      for i in 0..<count {
        let angle = 2.0 *
          @math.PI *
          (i.to_double() + debris_random.double()) /
          count.to_double()
        let outward = (1.0 + power * 3.0) *
          (0.45 + 0.75 * debris_random.double())
        chip(
          @math.cos(angle) * outward,
          1.15 + power * 2.45 * debris_random.double(),
          @math.sin(angle) * outward,
          0.045 + (0.035 + power * 0.05) * debris_random.double(),
        )
      }
    }
  }
}
