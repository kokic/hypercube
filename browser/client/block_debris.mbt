///|
let foliage_faces : Array[FixedArray[String?]] = @block.blocks
  .filter(block => block.material is TintedLeaf)
  .map(block => block.faces.all())

///|
/// Keep repeated texels so common colors stay common.
fn GameRuntime::set_debris_palette(
  self : GameRuntime,
  name : String,
  rgba : @ffi.Uint8Array,
  first : Int32,
  stride : Int32,
  width : Int32,
  height : Int32,
) -> Unit {
  // Leaf particles receive the biome tint, so sample only the foliage
  // part of the cutout mask, never the fixed-color fruit.
  let foliage = foliage_faces.any(faces => faces.contains(Some(name)))
  let colors = []
  for y in 0..<height {
    for x in 0..<width {
      let i = (first + y * stride + x) * 4
      let alpha = rgba.get(i + 3)
      if alpha > 0 && (!foliage || alpha == 255) {
        colors.push(
          (rgba.get(i) << 16) | (rgba.get(i + 1) << 8) | rgba.get(i + 2),
        )
      }
    }
  }
  if !colors.is_empty() {
    self.debris_palettes[name] = colors
  }
}

///|
let debris_random : @random.Rand = @util.random_time_based()

///|
fn GameRuntime::debris_sampler(
  self : GameRuntime,
  block : @block.Block,
  x : Int32,
  z : Int32,
) -> () -> Int32 {
  let faces = []
  for face in block.faces.all() {
    if face is Some(name) && self.debris_palettes.get(name) is Some(colors) {
      faces.push(colors)
    }
  }
  let shade = self.debris_shader(block, x, z)
  () => {
    guard !faces.is_empty() else { shade(0xffffff) }
    let colors = faces[debris_random.int(limit=faces.length())]
    shade(colors[debris_random.int(limit=colors.length())])
  }
}

///|
fn GameRuntime::emit_mining_chips(
  self : GameRuntime,
  hit : @level.RaycastResult,
) -> Unit {
  let pos = hit.block
  guard @block.lookup_by_internal_id(hit.internal_id) is Some(block) else {
    return
  }
  let sample = self.debris_sampler(block, pos.x, pos.z)
  let (nx, ny, nz) = hit.face.normal()
  let (u, v, w) = hit.click
  let x = pos.x.to_double() + u.to_double() + nx.to_double() * 0.035
  let y = pos.y.to_double() + v.to_double() + ny.to_double() * 0.035
  let z = pos.z.to_double() + w.to_double() + nz.to_double() * 0.035
  let gravity = 14.0
  for _ in 0..<4 {
    let kick = 1.35 + debris_random.double() * 0.6
    fn velocity(normal : Int32, lift : Double) -> Double {
      if normal == 0 {
        lift + (debris_random.double() - 0.5) * 2.4
      } else {
        normal.to_double() * kick
      }
    }
    emit_particle(
      x,
      y,
      z,
      velocity(nx, 0.0),
      velocity(ny, 0.8),
      velocity(nz, 0.0),
      gravity,
      2.0 * kick / gravity,
      0.035 + debris_random.double() * 0.03,
      sample(),
    )
  }
}

///|
fn GameRuntime::emit_block_debris(
  self : GameRuntime,
  id : UInt32,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Unit {
  guard @block.lookup_by_internal_id(id) is Some(block) else { return }
  let chunks = self.chunk_runtime
  let boxes = @level.bounds_at(block, chunks.chunk_map, chunks.chunk_size, x, y, z)
    .outline_boxes()
  guard !boxes.is_empty() else { return }
  let sample = self.debris_sampler(block, x, z)
  for i in 0..<18 {
    let bounds = boxes[i % boxes.length()]
    let dx = debris_random.double() - 0.5
    let dy = debris_random.double() - 0.5
    let dz = debris_random.double() - 0.5
    fn position(axis : Int32, offset : Double) -> Double {
      let lo = bounds.min[axis].to_double()
      lo + (offset + 0.5) * (bounds.max[axis].to_double() - lo)
    }
    emit_particle(
      x.to_double() + position(0, dx),
      y.to_double() + position(1, dy),
      z.to_double() + position(2, dz),
      dx * 3.6,
      1.45 + dy * 3.2,
      dz * 3.6,
      14.0,
      0.32 + debris_random.double() * 0.2,
      0.055 + debris_random.double() * 0.065,
      sample(),
    )
  }
}
