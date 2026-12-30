///|
struct LightColumn {
  opacity : FixedArray[Byte]
  luminance : FixedArray[Byte]
  sky : FixedArray[Byte]
  sky_seeds : FixedArray[Int32]
  emitters : FixedArray[Int32]
  surface_y : FixedArray[Int32?]
}

///|
/// Derived optical data and direct sky, updated when terrain changes rather
/// than re-reading the entire world height for every propagation task.
pub struct LightCache {
  size : Int32
  min_cy : Int32
  max_cy : Int32
  columns : @hashmap.HashMap[String, LightColumn]
  lookup : @hashmap.HashMap[UInt32, (Byte, Byte)]
}

///|
pub fn LightCache::new(
  size : Int32,
  world_min_y : Int32,
  world_max_y : Int32,
) -> LightCache {
  let lookup : @hashmap.HashMap[UInt32, (Byte, Byte)] = @hashmap.HashMap([])
  for entry in @block.collect_block_light_info() {
    lookup[entry[0].reinterpret_as_uint()] = (
      entry[1].to_byte(),
      entry[2].to_byte(),
    )
  }
  {
    size,
    min_cy: @util.floor_div(world_min_y, size),
    max_cy: @util.floor_div(world_max_y, size),
    columns: @hashmap.HashMap([]),
    lookup,
  }
}

///|
fn direct_sky_below(above : Int32, opacity : Int32) -> Int32 {
  if opacity >= MAX_LIGHT {
    0
  } else if opacity == 0 && (above == MAX_LIGHT || !ENABLE_SKY_FLOOD_FILL) {
    above
  } else {
    let next = above - opacity - 1
    if next > 0 {
      next
    } else {
      0
    }
  }
}

///|
fn LightCache::refresh_shaft(
  self : LightCache,
  column : LightColumn,
  xz : Int32,
) -> Unit {
  let plane = self.size * self.size
  for i = column.sky.length() - plane + xz; i >= 0; i = i - plane {
    let above = if i + plane >= column.sky.length() {
      MAX_LIGHT
    } else {
      column.sky[i + plane].to_int()
    }
    let next = direct_sky_below(above, column.opacity[i].to_int()).to_byte()
    let chunk = i / (plane * self.size)
    if column.sky[i] > 0 {
      column.sky_seeds[chunk] = column.sky_seeds[chunk] - 1
    }
    if next > 0 {
      column.sky_seeds[chunk] = column.sky_seeds[chunk] + 1
    }
    column.sky[i] = next
  }
}

///|
pub fn LightCache::update_column(
  self : LightCache,
  chunks : @hashmap.HashMap[String, Array[UInt32]],
  x : Int32,
  z : Int32,
) -> Unit {
  let plane = self.size * self.size
  let cells = plane * self.size
  let height = self.max_cy - self.min_cy + 1
  let count = height * cells
  let column = LightColumn::{
    opacity: FixedArray::make(count, MAX_LIGHT.to_byte()),
    luminance: FixedArray::make(count, 0),
    sky: FixedArray::make(count, 0),
    sky_seeds: FixedArray::make(height, 0),
    emitters: FixedArray::make(height, 0),
    surface_y: FixedArray::make(plane, None),
  }
  for cy in self.min_cy..<=self.max_cy {
    guard chunks.get(chunk_key_by_chunk_xyz(x, cy, z)) is Some(data) else {
      continue
    }
    for i in 0..<cells {
      guard i < data.length() else { break }
      // The pass is bottom-up. Glass and other clear roofs count even when
      // their direct skylight is indistinguishable from air.
      let id = data[i]
      if id != @schema.AIR_ID {
        column.surface_y[i % plane] = Some(cy * self.size + i / plane)
      }
      let (opacity, luminance) = self.lookup.get(id).unwrap_or((15, 0))
      let index = (cy - self.min_cy) * cells + i
      column.opacity[index] = opacity
      column.luminance[index] = luminance
      if luminance > 0 {
        let chunk = cy - self.min_cy
        column.emitters[chunk] = column.emitters[chunk] + 1
      }
    }
  }
  for xz in 0..<(self.size * self.size) {
    self.refresh_shaft(column, xz)
  }
  self.columns[chunk_column_key_by_chunk_xz(x, z)] = column
}

///|
pub fn LightCache::surface_y(self : LightCache, cell : BlockAddress) -> Int32? {
  guard self.columns.get(cell.column_key()) is Some(column) else { None }
  column.surface_y[cell.z * self.size + cell.x]
}

///|
/// Return whether opacity changed, requiring a vertical sky invalidation.
pub fn LightCache::update_block(
  self : LightCache,
  chunks : @hashmap.HashMap[String, Array[UInt32]],
  wx : Int32,
  wy : Int32,
  wz : Int32,
  id : UInt32,
) -> Bool {
  let cx = @util.floor_div(wx, self.size)
  let cz = @util.floor_div(wz, self.size)
  guard self.columns.get(chunk_column_key_by_chunk_xz(cx, cz)) is Some(column) else {
    false
  }
  let x = wx - cx * self.size
  let z = wz - cz * self.size
  let xz = z * self.size + x
  let top = column.surface_y[xz]
  if id != @schema.AIR_ID {
    column.surface_y[xz] = Some(wy.max(top.unwrap_or(wy)))
  } else if top == Some(wy) {
    column.surface_y[xz] = find_surface_y(
      chunks, self.size, self.min_cy, @util.floor_div(wy, self.size), cx, cz, x, z,
    )
  }
  let index = (wy - self.min_cy * self.size) * self.size * self.size + xz
  let (opacity, luminance) = self.lookup.get(id).unwrap_or((15, 0))
  let changed = column.opacity[index] != opacity
  column.opacity[index] = opacity
  let chunk = index / (self.size * self.size * self.size)
  if column.luminance[index] > 0 {
    column.emitters[chunk] = column.emitters[chunk] - 1
  }
  if luminance > 0 {
    column.emitters[chunk] = column.emitters[chunk] + 1
  }
  column.luminance[index] = luminance
  if changed {
    self.refresh_shaft(column, xz)
  }
  changed
}

///|
pub fn LightCache::remove_column(
  self : LightCache,
  x : Int32,
  z : Int32,
) -> Unit {
  self.columns.remove(chunk_column_key_by_chunk_xz(x, z))
}

///|
/// Full sky is uniform only if no emitter can reach the padded output.
pub fn LightCache::uniform_light(self : LightCache, key : String) -> Bytes? {
  let pad = self.size + 2
  let cells = pad * pad * pad
  if USE_FIXED_LIGHT {
    return Some(Bytes::make(cells, @util.pack_light(MAX_LIGHT, MAX_LIGHT)))
  }
  let (cx, cy, cz) = chunk_xyz_by_chunk_key(key)
  let halo = (MAX_LIGHT + self.size - 1) / self.size
  // The padding above the world is open sky even over a solid top layer.
  let open_top = cy == self.max_cy
  let mut has_sky = open_top
  let mut has_emitter = false
  for x in (cx - halo)..<=(cx + halo) {
    for z in (cz - halo)..<=(cz + halo) {
      guard self.columns.get(chunk_column_key_by_chunk_xz(x, z)) is Some(column) else {
        continue
      }
      for y in (cy - halo)..<=(cy + halo) {
        guard y >= self.min_cy && y <= self.max_cy else { continue }
        let chunk = y - self.min_cy
        has_sky = has_sky || column.sky_seeds[chunk] > 0
        has_emitter = has_emitter ||
          (ENABLE_TORCH_LIGHTING && column.emitters[chunk] > 0)
      }
    }
  }
  guard has_sky || has_emitter else { return Some(Bytes::make(cells, 0)) }
  // Smoothed padding also samples cells outside the padded output.
  guard !ENABLE_SMOOTH_LIGHTING else { return None }
  let plane = self.size * self.size
  let full = MAX_LIGHT.to_byte()
  let mut dark = !open_top
  let mut bright = !has_emitter
  for x in -1..<=self.size {
    for z in -1..<=self.size {
      let wx = cx * self.size + x
      let wz = cz * self.size + z
      let nx = @util.floor_div(wx, self.size)
      let nz = @util.floor_div(wz, self.size)
      let column = self.columns.get(chunk_column_key_by_chunk_xz(nx, nz))
      for y in -1..<=self.size {
        if open_top && y == self.size {
          continue
        }
        let index = (cy * self.size + y - self.min_cy * self.size) * plane +
          (wz - nz * self.size) * self.size +
          wx -
          nx * self.size
        if column is Some(data) && index >= 0 && index < data.sky.length() {
          dark = dark && data.opacity[index] == full && data.luminance[index] == 0
          bright = bright && data.sky[index] == full
        } else {
          bright = false
        }
        guard dark || bright else { return None }
      }
    }
  }
  let light : Byte = if bright { @util.pack_light(MAX_LIGHT, 0) } else { 0 }
  Some(Bytes::make(cells, light))
}
