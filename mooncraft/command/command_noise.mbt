///|
/// width and depth of the generated square terrain plane (in blocks)
const NOISE_DEFAULT_SIZE : Int32 = 16

///|
/// maximum terrain plane size (in blocks)
const NOISE_MAX_SIZE : Int32 = 64

///|
/// number of stacked noise layers; more octaves produces finer detail and more rugged terrain
const NOISE_DEFAULT_OCTAVES : Int32 = 4

///|
/// maximum number of octaves
const NOISE_MAX_OCTAVES : Int32 = 8

///|
/// base spatial frequency of the noise; lower values yield smoother, broader features
const NOISE_DEFAULT_FREQUENCY : Double = 0.05

///|
/// minimum noise frequency
const NOISE_MIN_FREQUENCY : Double = 0.01

///|
/// maximum noise frequency
const NOISE_MAX_FREQUENCY : Double = 1.0

///|
/// vertical height multiplier applied to the noise value; controls maximum terrain elevation
const NOISE_DEFAULT_AMPLITUDE : Double = 32.0

///|
/// maximum noise amplitude
const NOISE_MAX_AMPLITUDE : Double = 128.0

///|
/// number of dirt/soil blocks placed above the stone layer, with grass on the very top
const NOISE_DEFAULT_SOIL_DEPTH : Int32 = 3

///|
/// minimum soil layer thickness (in blocks)
const NOISE_MIN_SOIL_DEPTH : Int32 = 1

///|
/// maximum soil layer thickness (in blocks)
const NOISE_MAX_SOIL_DEPTH : Int32 = 10

///|
priv struct NoiseTarget {
  position : @schema.BlockPos
  size : Int32
  seed : UInt32
  frequency : Double
  octaves : Int32
  amplitude : Double
  soil_depth : Int32
}

///|
fn NoiseTarget::center_x(target : NoiseTarget) -> Int32 {
  target.position.x + target.size / 2
}

///|
fn NoiseTarget::center_z(target : NoiseTarget) -> Int32 {
  target.position.z + target.size / 2
}

///|
fn noise_writes(
  chunk : @chunk.ChunkRuntime,
  target : NoiseTarget,
) -> Array[@chunk.BlockWrite] raise CommandError {
  let writes : Array[@chunk.BlockWrite] = []
  let chunks = chunk.chunk_map()
  let bedrock = @block.lookup_by_name("bedrock").unwrap().internal_id()
  let grass = @block.lookup_by_name("grass").unwrap().internal_id()
  let dirt = @block.lookup_by_name("dirt").unwrap().internal_id()
  let stone = @block.lookup_by_name("stone").unwrap().internal_id()
  let noise = @util.PerlinNoise::new(seed=target.seed)
  for dx in 0..<target.size {
    for dz in 0..<target.size {
      let wx = target.position.x + dx
      let wz = target.position.z + dz
      let fbm_val = @biome.fbm2d(
        noise,
        wx.to_double() * target.frequency,
        wz.to_double() * target.frequency,
        target.octaves,
        2.0,
        0.5,
      )
      let height_offset = (fbm_val * target.amplitude).to_int()
      let top = target.position.y.max(target.position.y + height_offset)
      let bottom = target.position.y.min(target.position.y + height_offset)
      for wy in bottom..<top {
        // Even a matching grass block on the Design floor is outside the edit.
        guard chunk.world.can_edit_block(wx, wy, wz) &&
          @level.get_block_id(chunks, chunk.chunk_size, wx, wy, wz) is Some(current) else {
          raise CommandError::UnloadedTerrain
        }
        guard current != bedrock else { raise CommandError::TerrainHitsBedrock }
        let id = if wy == top - 1 {
          grass
        } else if wy >= top - target.soil_depth {
          dirt
        } else {
          stone
        }
        if current != id {
          writes.push({ x: wx, y: wy, z: wz, id, })
        }
      }
    }
  }
  writes
}
