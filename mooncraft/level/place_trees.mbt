///|
pub struct PlacementParams {
  /// Noise frequency controlling density variation scale. 
  /// higher => faster changes over space.
  freq : Double
  /// Density threshold; higher => fewer trees.
  threshold : Double
  /// Minimum spacing between candidate placements (cell size in blocks).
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
fn sample_vegetation_cell_offset(
  cell_x : Int32,
  cell_z : Int32,
  spacing : Int32,
) -> (Int32, Int32) {
  let ox = @util.Noise::fast(cell_x * 73856093 + cell_z * 19349663 + 9119)
  let oz = @util.Noise::fast(cell_x * 83492791 + cell_z * 297121507 + 2971)
  let max_offset = spacing - 1
  let offset_x = ((ox + 1.0) * 0.5 * max_offset.to_double()).round().to_int()
  let offset_z = ((oz + 1.0) * 0.5 * max_offset.to_double()).round().to_int()
  (offset_x, offset_z)
}

///|
fn vegetation_density_at_anchor(
  noise : @util.PerlinNoise,
  wx : Int32,
  wz : Int32,
  params : PlacementParams,
) -> Double? {
  let spacing = params.min_spacing
  let jitter = if spacing <= 1 {
    0.0
  } else {
    let cell_x = @util.floor_div(wx, spacing)
    let cell_z = @util.floor_div(wz, spacing)
    let (ox, oz) = sample_vegetation_cell_offset(cell_x, cell_z, spacing)
    guard wx == cell_x * spacing + ox && wz == cell_z * spacing + oz else {
      return None
    }
    @util.Noise::fast(cell_x * 961748927 + cell_z * 982451653 + 719) * 0.22
  }
  Some(
    noise.gen2d(wx.to_double() * params.freq, wz.to_double() * params.freq) +
    jitter,
  )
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
fn tree_profile_for_biome(
  noise : @util.PerlinNoise,
  wx : Int32,
  wz : Int32,
  biome : @biome.Biome,
  oak_log : @block.Block,
  birch_log : @block.Block,
  spruce_log : @block.Block,
  acacia_log : @block.Block,
  jungle_log : @block.Block,
) -> (PlacementParams, @block.Block)? {
  let mix = noise.gen2d(wx.to_double() * 0.013, wz.to_double() * 0.013)
  match biome {
    @biome.Plains =>
      if mix > 0.58 {
        Some((plains_tree_params, birch_log))
      } else if mix < -0.62 {
        Some((plains_tree_params, acacia_log))
      } else {
        Some((plains_tree_params, oak_log))
      }
    @biome.Forest =>
      if mix > 0.45 {
        Some((forest_tree_params, spruce_log))
      } else if mix > 0.1 {
        Some((forest_tree_params, birch_log))
      } else if mix < -0.5 {
        Some((forest_tree_params, jungle_log))
      } else {
        Some((forest_tree_params, oak_log))
      }
    @biome.Mountains => Some((mountain_tree_params, spruce_log))
    @biome.WindsweptHills => Some((mountain_tree_params, spruce_log))
    @biome.River =>
      if mix > 0.4 {
        Some((river_tree_params, jungle_log))
      } else {
        Some((river_tree_params, oak_log))
      }
    @biome.FrozenRiver => Some((frozen_river_tree_params, spruce_log))
    @biome.DesertLakes => Some((desert_lakes_tree_params, acacia_log))
    @biome.Desert => Some((desert_lakes_tree_params, acacia_log))
    _ => None
  }
}

///|
fn can_place_tree_on_biome_surface(
  biome : @biome.Biome,
  base : UInt32,
  grass : UInt32,
  dirt : UInt32,
  sand : UInt32,
  snow : UInt32,
) -> Bool {
  match biome {
    @biome.Desert => base == sand
    @biome.DesertLakes => base == sand
    @biome.Beach => false
    @biome.Ocean => false
    @biome.DeepOcean => false
    @biome.Mountains => base == grass || base == snow || base == dirt
    @biome.WindsweptHills => base == grass || base == snow || base == dirt
    _ => base == grass || base == dirt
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
            fruiting=true,
            seed=world.seed(),
          )
        }
      }
    }
  }
}

///|
fn place_biome_trees_in_chunk_with_biome(
  world : World,
  chunk : Chunk,
  surface_biome_at : (Int32, Int32) -> @biome.Biome,
  is_grass : (UInt32) -> Bool,
) -> Unit {
  world.apply_pending_to_chunk(chunk)
  let region = ChunkRegion::new(world, chunk)

  // blocks
  let air = @schema.AIR_ID
  let grass_id = @block.lookup_by_name("grass").unwrap().internal_id()
  let dirt_id = @block.lookup_by_name("dirt").unwrap().internal_id()
  let sand_id = @block.lookup_by_name("sand").unwrap().internal_id()
  let snow_id = @block.lookup_by_name("classic.snow").unwrap().internal_id()
  let oak_log = @block.lookup_by_name("classic.oak_log").unwrap()
  let birch_log = @block.lookup_by_name("classic.birch_log").unwrap()
  let spruce_log = @block.lookup_by_name("classic.spruce_log").unwrap()
  let acacia_log = @block.lookup_by_name("classic.acacia_log").unwrap()
  let jungle_log = @block.lookup_by_name("classic.jungle_log").unwrap()
  let leaves_id = @block.lookup_by_name("oak_leaves").unwrap().internal_id()

  // placement
  for rx in 0..<CHUNK_X_SIZE {
    for rz in 0..<CHUNK_Z_SIZE {
      let (wx, _, wz) = chunk.block_rxyz_to_block_xyz(rx, 0, rz)
      let biome = surface_biome_at(wx, wz)
      guard tree_profile_for_biome(
          world.noise,
          wx,
          wz,
          biome,
          oak_log,
          birch_log,
          spruce_log,
          acacia_log,
          jungle_log,
        )
        is Some((params, log_block)) else {
        continue
      }
      if should_place_oak(world.noise, wx, wz, params) &&
        rx >= 2 &&
        rx <= CHUNK_X_SIZE - 3 &&
        rz >= 2 &&
        rz <= CHUNK_Z_SIZE - 3 {
        guard find_tree_base_ry(chunk, rx, rz, air) is Some(base_ry) else {
          continue
        }
        let base = chunk.get_tile(rx, base_ry, rz)
        if can_place_tree_on_biome_surface(
            biome, base, grass_id, dirt_id, sand_id, snow_id,
          ) &&
          (
            is_grass(base) ||
            base == dirt_id ||
            base == sand_id ||
            base == snow_id
          ) {
          let (_, surface, _) = chunk.block_rxyz_to_block_xyz(rx, base_ry, rz)
          @feature.place_oak_tree_genus(
            (x, y, z, id) => region.set_block(x, y, z, id),
            wx,
            surface,
            wz,
            filler_log=log_block,
            filler_leaves=leaves_id,
            fruiting=log_block.internal_id() == oak_log.internal_id(),
            seed=world.seed(),
          )
        }
      }
    }
  }
}

///|
/// Biome-aware tree placement for Infinite world.
/// Uses oak tree feature geometry with species-specific log/leaves fillers.
pub fn place_biome_trees_in_chunk(
  world : World,
  chunk : Chunk,
  is_grass~ : (UInt32) -> Bool = internal_id => {
    internal_id == @block.lookup_by_name("grass").unwrap().internal_id()
  },
) -> Unit {
  place_biome_trees_in_chunk_with_biome(
    world,
    chunk,
    (wx, wz) => terrain_column(world, wx, wz).surface_biome,
    is_grass,
  )
}
