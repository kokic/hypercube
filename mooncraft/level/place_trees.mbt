///|
pub struct PlacementParams {
  /// Noise frequency controlling density variation scale.
  /// higher => faster changes over space.
  freq : Double
  /// Density threshold; higher => fewer trees.
  threshold : Double
  /// Side length of a cell containing one jittered candidate.
  min_spacing : Int32
}

///|
pub const TREE_MIN_SPACE : Int32 = 4

///|
/// Default oak tree density for plains.
pub let plains_tree_params : PlacementParams = PlacementParams::{
  freq: 0.08,
  threshold: 0.08,
  min_spacing: TREE_MIN_SPACE + 3,
}

///|
pub let forest_tree_params : PlacementParams = PlacementParams::{
  freq: 0.08,
  threshold: -0.08,
  min_spacing: TREE_MIN_SPACE,
}

///|
pub let mountain_tree_params : PlacementParams = PlacementParams::{
  freq: 0.08,
  threshold: 0.14,
  min_spacing: TREE_MIN_SPACE + 2,
}

///|
pub let river_tree_params : PlacementParams = PlacementParams::{
  freq: 0.08,
  threshold: 1.0,
  min_spacing: TREE_MIN_SPACE + 10,
}

///|
pub let frozen_river_tree_params : PlacementParams = PlacementParams::{
  freq: 0.08,
  threshold: 1.0,
  min_spacing: TREE_MIN_SPACE + 10,
}

///|
pub let desert_lakes_tree_params : PlacementParams = PlacementParams::{
  freq: 0.08,
  threshold: 0.3,
  min_spacing: TREE_MIN_SPACE + 5,
}

///|
priv struct VegetationAnchor {
  wx : Int32
  wz : Int32
  jitter : Double
}

///|
fn VegetationAnchor::new(
  cell_x : Int32,
  cell_z : Int32,
  spacing : Int32,
) -> VegetationAnchor {
  guard spacing > 1 else { { wx: cell_x, wz: cell_z, jitter: 0.0, } }
  let ox = @util.Noise::fast(cell_x * 73856093 + cell_z * 19349663 + 9119)
  let oz = @util.Noise::fast(cell_x * 83492791 + cell_z * 297121507 + 2971)
  let max_offset = (spacing - 1).to_double()
  {
    wx: cell_x * spacing + ((ox + 1.0) * 0.5 * max_offset).round().to_int(),
    wz: cell_z * spacing + ((oz + 1.0) * 0.5 * max_offset).round().to_int(),
    jitter: @util.Noise::fast(cell_x * 961748927 + cell_z * 982451653 + 719) *
    0.22,
  }
}

///|
fn VegetationAnchor::density(
  self : VegetationAnchor,
  noise : @util.PerlinNoise,
  params : PlacementParams,
) -> Double {
  noise.gen2d(
    self.wx.to_double() * params.freq,
    self.wz.to_double() * params.freq,
  ) +
  self.jitter
}

///|
fn vegetation_density_at_anchor(
  noise : @util.PerlinNoise,
  wx : Int32,
  wz : Int32,
  params : PlacementParams,
) -> Double? {
  let spacing = params.min_spacing.max(1)
  let anchor = VegetationAnchor::new(
    @util.floor_div(wx, spacing),
    @util.floor_div(wz, spacing),
    spacing,
  )
  guard wx == anchor.wx && wz == anchor.wz else { None }
  Some(anchor.density(noise, params))
}

///|
pub fn should_place_oak(
  noise : @util.PerlinNoise,
  wx : Int32,
  wz : Int32,
  params : PlacementParams,
) -> Bool {
  vegetation_density_at_anchor(noise, wx, wz, params).map_or(false, density => {
    density > params.threshold
  })
}

///|
priv struct TreeSite {
  mix : Double
  snowy : Bool
  form : @feature.OakForm
}

///|
priv struct TreeHabitat {
  biomes : Array[@biome.Biome]
  params : PlacementParams
  species : (TreeSite) -> @block.TreeSpecies
}

///|
let tree_habitats : Array[TreeHabitat] = [
  {
    biomes: [@biome.Plains],
    params: plains_tree_params,
    species: site => {
      if site.mix > 0.58 {
        Birch
      } else if site.mix < -0.62 {
        Acacia
      } else {
        Oak
      }
    },
  },
  {
    biomes: [@biome.Forest],
    params: forest_tree_params,
    species: site => {
      match site.mix {
        p if site.snowy || p > 0.45 => Spruce
        p if p > 0.1 => Birch
        p if p < -0.5 => Jungle
        // Never widen a compact natural crown into a saved player or berth.
        p if p < -0.15 && !(site.form is Compact) => DarkOak
        _ => Oak
      }
    },
  },
  {
    biomes: [@biome.Mountains, @biome.WindsweptHills],
    params: mountain_tree_params,
    species: _ => Spruce,
  },
  {
    biomes: [@biome.River],
    params: river_tree_params,
    species: site => if site.mix > 0.4 { Jungle } else { Oak },
  },
  {
    biomes: [@biome.FrozenRiver],
    params: frozen_river_tree_params,
    species: _ => Spruce,
  },
  {
    biomes: [@biome.Desert, @biome.DesertLakes],
    params: desert_lakes_tree_params,
    species: _ => Acacia,
  },
]

///|
fn can_place_tree_on_biome_surface(
  biome : @biome.Biome,
  base : UInt32,
  palette : TerrainBlockPalette,
) -> Bool {
  match biome {
    @biome.Desert | @biome.DesertLakes => base == palette.sand
    @biome.Beach | @biome.Ocean | @biome.DeepOcean => false
    @biome.Forest | @biome.Mountains | @biome.WindsweptHills =>
      base == palette.grass || base == palette.snow || base == palette.dirt
    _ => base == palette.grass || base == palette.dirt
  }
}

///|
fn find_tree_base_ry(
  chunk : Chunk,
  rx : Int32,
  rz : Int32,
  air : UInt32,
) -> Int32? {
  for ry = CHUNK_Y_SIZE - 2; ry >= 0; {
    let base = chunk.get_tile(rx, ry, rz)
    let above = chunk.get_tile(rx, ry + 1, rz)
    if base != air && above == air {
      return Some(ry)
    }
    continue ry - 1
  } nobreak {
    None
  }
}

///|
pub fn place_oak_trees_in_chunk(
  world : World,
  chunk : Chunk,
  params~ : PlacementParams = plains_tree_params,
  is_grass~ : (UInt32) -> Bool = internal_id => {
    internal_id == @block.lookup_by_name("grass").unwrap().internal_id()
  },
) -> Unit {
  world.apply_pending_to_chunk(chunk)
  let region = ChunkRegion::new(world, chunk)
  let air = @schema.AIR_ID
  for rx in 0..<CHUNK_X_SIZE {
    for rz in 0..<CHUNK_Z_SIZE {
      let (wx, _, wz) = chunk.block_rxyz_to_block_xyz(rx, 0, rz)
      if should_place_oak(world.noise, wx, wz, params) &&
        rx >= 2 &&
        rx <= CHUNK_X_SIZE - 3 &&
        rz >= 2 &&
        rz <= CHUNK_Z_SIZE - 3 {
        guard find_tree_base_ry(chunk, rx, rz, air) is Some(base_ry) else {
          continue
        }
        let base = chunk.get_tile(rx, base_ry, rz)
        if is_grass(base) {
          let (_, surface, _) = chunk.block_rxyz_to_block_xyz(rx, base_ry, rz)
          let setter = fn(
            x : Int32,
            y : Int32,
            z : Int32,
            id : UInt32,
          ) -> Unit {
            region.set_block(x, y, z, id)
          }
          @feature.place_oak_tree_genus(
            setter,
            wx,
            surface,
            wz,
            crown=Fruiting,
            seed=world.seed(),
          )
        }
      }
    }
  }
}

///|
/// Only roots must be below this line in the uncompressed terrain field.
const TREE_LINE_FIELD_Y : Double = 144.0

///|
pub struct TreeBlock {
  x : Int32
  y : Int32
  z : Int32
  id : UInt32
}

///|
pub struct Tree {
  priv log_id : UInt32
  blocks : Array[TreeBlock]
}

///|
/// A sapling and every destination chunk use the same seed and soil position.
pub fn World::tree(
  self : World,
  species : @block.TreeSpecies,
  soil : @schema.BlockPos,
  form~ : @feature.OakForm = @feature.oak_form(self.seed(), soil.x, soil.y, soil.z),
) -> Tree {
  let log = @block.lookup_by_name(species.wood().log).unwrap()
  let blocks : Array[TreeBlock] = []
  let emit = (x, y, z, id) => blocks.push({ x, y, z, id, })
  let { x, y, z } = soil
  fn oak(crown : @feature.OakCrown) -> Unit {
    @feature.place_oak_tree_genus(
      emit,
      x,
      y,
      z,
      filler_log=log,
      crown~,
      form~,
      seed=self.seed(),
    )
  }
  match species {
    Spruce => @feature.place_spruce_tree(emit, x, y, z, log, self.seed())
    Oak => oak(Fruiting)
    DarkOak => oak(Dark)
    Birch | Acacia | Jungle => oak(Plain)
  }
  { log_id: log.internal_id(), blocks, }
}

///|
fn TreeBlock::place_in(self : TreeBlock, chunks : Array[Chunk]) -> Unit {
  let origin = chunks[0]
  let address = BlockAddress::new(CHUNK_X_SIZE, self.x, self.y, self.z)
  let layer = address.cy - origin.y
  guard address.cx == origin.x &&
    address.cz == origin.z &&
    layer >= 0 &&
    layer < chunks.length() else {
    return
  }
  let placement = BlockPlacement::{
    index: address.index(CHUNK_X_SIZE),
    id: self.id,
  }
  placement.apply(chunks[layer])
}

///|
fn TreeHabitat::place_at(
  self : TreeHabitat,
  anchor : VegetationAnchor,
  world : World,
  chunks : Array[Chunk],
  columns : Array[TerrainColumnSample],
  palette : TerrainBlockPalette,
  canopy : Array[TreeBlock],
) -> Unit {
  let { wx, wz, .. } = anchor
  let cx = wx >> SHIFT_X
  let cz = wz >> SHIFT_Z
  let sample = if cx == chunks[0].x && cz == chunks[0].z {
    let rx = wx - cx * CHUNK_X_SIZE
    let rz = wz - cz * CHUNK_Z_SIZE
    Some(columns[rx * CHUNK_Z_SIZE + rz])
  } else {
    guard world.is_column_generated(cx, cz) else { return }
    None
  }
  let terrain = match sample {
    Some(column) => column.terrain
    None => terrain_column(world, wx, wz)
  }
  guard self.biomes.contains(terrain.surface_biome) else { return }
  // Outside the destination, only matching anchors need a carved height.
  let surface = match sample {
    Some(column) => column.surface
    None =>
      TerrainSurface::new(world, terrain, carved_surface_y(world, terrain))
  }
  let top = surface.top_solid_wy
  guard surface.above_ground is Exposed &&
    world.terrain_field_y(top) < TREE_LINE_FIELD_Y else {
    return
  }
  let base = surface.block(world, terrain, palette)
  guard can_place_tree_on_biome_surface(terrain.surface_biome, base, palette) else {
    return
  }
  let form = @feature.oak_form(world.seed(), wx, top, wz)
  let species = (self.species)({
    mix: world.noise.gen2d(wx.to_double() * 0.013, wz.to_double() * 0.013),
    snowy: base == palette.snow || freezes_surface_water(terrain.sample),
    form,
  })
  let tree = world.tree(species, @schema.BlockPos(wx, top, wz), form~)
  // Respect world boundaries and reserved structures, never chunk edges.
  let world_top = world.max_y()
  guard !tree.blocks.any(block => {
    block.y > world_top ||
    !world.is_column_generated(block.x >> SHIFT_X, block.z >> SHIFT_Z) ||
    (world.kind is Finite && nether_spire_intersects(world, block.x, block.y, block.z))
  }) else {
    return
  }
  for block in tree.blocks {
    if block.id == tree.log_id {
      block.place_in(chunks)
    } else {
      canopy.push(block)
    }
  }
}

///|
/// Each destination independently enumerates every tree that can reach it.
/// Habitat and global cell order break leaf ties; all trunks precede leaves.
fn place_biome_trees(
  world : World,
  chunks : Array[Chunk],
  columns : Array[TerrainColumnSample],
  palette : TerrainBlockPalette,
  station : Waystation?,
) -> Unit {
  let radius = @feature.TREE_CANOPY_RADIUS
  let x0 = chunks[0].x * CHUNK_X_SIZE - radius
  let z0 = chunks[0].z * CHUNK_Z_SIZE - radius
  let x1 = x0 + CHUNK_X_SIZE + 2 * radius - 1
  let z1 = z0 + CHUNK_Z_SIZE + 2 * radius - 1
  let canopy : Array[TreeBlock] = []
  for habitat in tree_habitats {
    let params = habitat.params
    let spacing = params.min_spacing
    let cx0 = @util.floor_div(x0, spacing)
    let cx1 = @util.floor_div(x1, spacing)
    let cz0 = @util.floor_div(z0, spacing)
    let cz1 = @util.floor_div(z1, spacing)
    for cx in cx0..<=cx1 {
      for cz in cz0..<=cz1 {
        let anchor = VegetationAnchor::new(cx, cz, spacing)
        guard anchor.wx >= x0 &&
          anchor.wx <= x1 &&
          anchor.wz >= z0 &&
          anchor.wz <= z1 &&
          anchor.density(world.noise, params) > params.threshold else {
          continue
        }
        if station is Some(site) && site.excludes_root(anchor.wx, anchor.wz) {
          continue
        }
        habitat.place_at(anchor, world, chunks, columns, palette, canopy)
      }
    }
  }
  for leaf in canopy {
    leaf.place_in(chunks)
  }
}
