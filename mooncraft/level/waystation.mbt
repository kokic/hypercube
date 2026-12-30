///|
priv struct Waystation {
  origin : @schema.BlockPos
  quarter_turns : Int32
}

///|
const STATION_RX : Int32 = (CHUNK_X_SIZE - @structure.WAYSTATION_SIZE) / 2

///|
const STATION_RZ : Int32 = (CHUNK_Z_SIZE - @structure.WAYSTATION_SIZE) / 2

///|
/// The outer chunk of each cell on every side stays vacant. In Finite the
/// world edges and the origin spire are all on these cell boundaries.
fn waystation_site(
  world : World,
  chunk : Chunk,
  columns : Array[TerrainColumnSample],
) -> Waystation? {
  let spacing = if world.kind is Finite { 4 } else { 6 }
  let cell_x = @util.floor_div(chunk.x, spacing)
  let cell_z = @util.floor_div(chunk.z, spacing)
  let salt = cell_x * 73856093 + cell_z * 19349663 + 15485863
  let choice = salted_seed(world.seed, salt.reinterpret_as_uint())
  let span = (spacing - 2).reinterpret_as_uint()
  let cx = cell_x * spacing + 1 + (choice % span).reinterpret_as_int()
  let cz = cell_z * spacing + 1 + (choice / span % span).reinterpret_as_int()
  guard chunk.x == cx && chunk.z == cz else { return None }
  let center = columns[CHUNK_X_SIZE / 2 * CHUNK_Z_SIZE + CHUNK_Z_SIZE / 2]
  guard center.terrain.surface_biome
    is (@biome.Plains | @biome.Forest | @biome.Desert) else {
    return None
  }
  // Include a walkable apron. Check actual post-carving cover, not the
  // preliminary biome height: a level cave mouth is not a foundation.
  let width = @structure.WAYSTATION_SIZE + 2
  let top = center.surface.top_solid_wy
  let floor = for i = 0, low = top, high = top; i < width * width; {
    let rx = STATION_RX - 1 + i / width
    let rz = STATION_RZ - 1 + i % width
    let column = columns[rx * CHUNK_Z_SIZE + rz]
    let y = column.surface.top_solid_wy
    guard column.surface.above_ground is Exposed &&
      column.density_at(y - 1) > 0.0 && column.density_at(y - 2) > 0.0 else {
      return None
    }
    let bottom = low.min(y)
    let crest = high.max(y)
    guard crest - bottom <= 2 else { return None }
    continue i + 1, bottom, crest
  } nobreak {
    (low + high) / 2
  }
  guard floor + @structure.WAYSTATION_TOP <= world.max_y() else { return None }
  Some({
    origin: @schema.BlockPos(
      chunk.x * CHUNK_X_SIZE + STATION_RX,
      floor,
      chunk.z * CHUNK_Z_SIZE + STATION_RZ,
    ),
    quarter_turns: (choice / span / span % 4U).reinterpret_as_int(),
  })
}

///|
/// A four-block inset contains both the roots within one canopy radius of
/// the building and their farthest leaves. No suppressed tree can contribute
/// to another column, so that column never has to sample this site.
fn Waystation::excludes_root(self : Waystation, wx : Int32, wz : Int32) -> Bool {
  let radius = @feature.TREE_CANOPY_RADIUS
  let x = wx - self.origin.x
  let z = wz - self.origin.z
  x >= -radius && x < @structure.WAYSTATION_SIZE + radius &&
  z >= -radius && z < @structure.WAYSTATION_SIZE + radius
}

///|
fn Waystation::place(
  self : Waystation,
  world : World,
  chunks : Array[Chunk],
  columns : Array[TerrainColumnSample],
  palette : TerrainBlockPalette,
) -> Unit {
  let { x, y, z } = self.origin
  fn put(dx : Int32, dy : Int32, dz : Int32, id : UInt32) -> Unit {
    let layer = ((y + dy) >> SHIFT_Y) - chunks[0].y
    if layer >= 0 && layer < chunks.length() {
      chunks[layer].set_block(
        x + dx, y + dy, z + dz, id, structure_air=world.structure_air,
      )
    }
  }
  // A low spot already supports the floor from one block below. Lower
  // only the high spots by one, keeping their natural surface material.
  for dx in 0..<@structure.WAYSTATION_SIZE {
    for dz in 0..<@structure.WAYSTATION_SIZE {
      let column = columns[(STATION_RX + dx) * CHUNK_Z_SIZE + STATION_RZ + dz]
      if column.surface.top_solid_wy > y {
        put(dx, 1, dz, @schema.AIR_ID)
        put(dx, 0, dz, column.surface.block(world, column.terrain, palette))
      }
    }
  }
  @structure.place_waystation(put, self.quarter_turns)
}
