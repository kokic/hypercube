///|
pub struct FieldMapMarker {
  x : Int32
  y : Int32
}

///|
pub struct FieldMapWaymarks {
  glyph : ReadOnlyArray[Int32]
  color : String
  cells : ReadOnlyArray[FieldMapMarker]
}

///|
pub struct FieldMapView {
  size : Int32
  rgba : @ffi.Uint8Array
  heading : Double
  camp : FieldMapMarker?
  waymarks : ReadOnlyArray[FieldMapWaymarks]
}

///|
priv struct MapSurface {
  ink : Int32?
  waymark : @genus.Waymark?
}

///|
fn GameRuntime::map_surface(self : GameRuntime, id : @schema.InternalID) -> MapSurface? {
  guard @block.lookup_by_internal_id(id) is Some(block) else { None }
  let waymark = match block.shape {
    Waymark(kind) => Some(kind)
    _ => None
  }
  Some({ ink: self.map_ink(block), waymark, })
}

///|
fn GameRuntime::map_ink(self : GameRuntime, block : @block.Block) -> Int32? {
  if block.is_water() {
    return Some(0x3983b5)
  }
  if block.material is TintedLeaf {
    return Some(0x397040)
  }
  if @block.is_grass(block.name) {
    return Some(0x96b95f)
  }
  // Use the exposed face's own nontransparent texels for ice, stone, roofs,
  // crops, etc. The palette is populated when the block atlas is loaded.
  guard block.faces.pos_y is Some(name) &&
    self.debris_palettes.get(name) is Some(colors) else { None }
  let count = colors.length()
  for i = 0, r = 0, g = 0, b = 0; i < count; {
    let rgb = colors[i]
    continue i + 1, r + (rgb >> 16), g + ((rgb >> 8) & 255), b + (rgb & 255)
  } nobreak {
    Some(((r / count) << 16) | ((g / count) << 8) | (b / count))
  }
}

///|
fn GameRuntime::field_map(self : GameRuntime) -> FieldMapView {
  let chunks = self.chunk_runtime
  let radius = chunks.render_distance().clamp(min=1, max=4) * chunks.chunk_size
  let size = radius * 2 + 1
  let pos = self.player_runtime.position()
  let left = pos[0].floor().to_int() - radius
  let top = pos[2].floor().to_int() - radius
  let rgba = @ffi.Uint8Array::new(size * size * 4)
  let surfaces : Map[@schema.InternalID, MapSurface?] = Map([])
  let marks : Map[@genus.Waymark, Array[FieldMapMarker]] = Map([])
  let previous : FixedArray[Int32?] = FixedArray::make(size, None)
  for y in 0..<size {
    let wz = top + y
    for x = 0, west = None; x < size; {
      let wx = left + x
      let north = previous[x]
      let height = chunks.surface_y(wx, wz)
      previous[x] = height
      guard height is Some(h) &&
        @level.get_block_id(chunks.chunk_map, chunks.chunk_size, wx, h, wz) is Some(id) &&
        surfaces.get_or_init(id, () => self.map_surface(id)) is Some(surface) else {
        continue x + 1, height
      }
      if surface.waymark is Some(kind) {
        marks.get_or_init(kind, () => []).push({ x, y })
      }
      guard surface.ink is Some(rgb) else { continue x + 1, height }
      // Relief lit from the northwest. A missing neighbor has no slope.
      let rise_n = (h - north.unwrap_or(h)).clamp(min=-2, max=2)
      let rise_w = (h - west.unwrap_or(h)).clamp(min=-2, max=2)
      let light = 100 + 9 * rise_n + 6 * rise_w
      let offset = (y * size + x) * 4
      for channel in 0..<3 {
        let value = (rgb >> (16 - channel * 8)) & 255
        rgba.set(offset + channel, (value * light / 100).min(255))
      }
      rgba.set(offset + 3, 255)
      continue x + 1, height
    }
  }
  let waymarks = @genus.waymarks.filter_map(kind => {
    guard marks.get(kind) is Some(cells) else { None }
    let color = match kind {
      Mine => "#c0e0ef"
      Farm => "#ffe266"
      Dock => "#69dbea"
    }
    Some(FieldMapWaymarks::{
      glyph: kind.glyph(),
      color,
      cells: ReadOnlyArray::from_array(cells),
    })
  })
  let camp = self.player_runtime.camp_spawn().bind(cot => {
    let x = cot.x - left
    let y = cot.z - top
    guard x >= 0 && x < size && y >= 0 && y < size else { None }
    Some(FieldMapMarker::{ x, y })
  })
  // Yaw starts at east (+X) and increases towards south (+Z).
  let turn = 2.0 * @math.PI
  let angle = (self.player_runtime.yaw() + @math.PI * 0.5) % turn
  { size, rgba, heading: (angle + turn) % turn, camp, waymarks, }
}
