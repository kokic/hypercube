///|
/// Owns all CPU-side chunk streaming, lighting, and mesh invalidation state.
pub struct ChunkRuntime {
  priv meshes : SectionMeshes
  priv lighting : ChunkLighting
  priv streaming : ColumnScheduler
  world : @level.World
  chunk_map : @hashmap.HashMap[String, Array[UInt32]]
  chunk_size : Int32
  chunk_min_y : Int32
  chunk_max_y : Int32
  mut render_distance : Int32
  section_size : Int32
  sections_per_axis : Int32
  generation_budget : Int32
  generation_work_budget : Int32
  mesh_budget : Int32
  priv mut edits : BlockEdits
  mut edit_revision : Int32
}

///|
pub fn ChunkRuntime::new(
  world : @level.World,
  initial_chunk : Array[UInt32],
  render_distance~ : Int32 = DEFAULT_CHUNK_RENDER_DISTANCE,
  section_size~ : Int32 = CHUNK_SECTION_SIZE,
  generation_budget~ : Int32 = CHUNK_GENERATION_BUDGET,
  generation_work_budget~ : Int32 = CHUNK_GENERATION_WORK_BUDGET,
  mesh_budget~ : Int32 = CHUNK_MESH_BUDGET,
  spawn_chunk_x~ : Int32 = 0,
  spawn_chunk_z~ : Int32 = 0,
) -> ChunkRuntime {
  let chunk_size = @level.CHUNK_X_SIZE
  let normalized_section_size = if section_size > 0 &&
    chunk_size % section_size == 0 {
    section_size
  } else {
    chunk_size
  }
  let chunk_map : @hashmap.HashMap[String, Array[UInt32]] = @hashmap.HashMap([])
  let chunk_min_y = @util.floor_div(world.min_y(), chunk_size)
  let chunk_max_y = @util.floor_div(world.max_y(), chunk_size)
  let loaded_columns : @hashmap.HashMap[String, Bool] = @hashmap.HashMap([])
  let dirty_lights : @hashmap.HashMap[String, Bool] = @hashmap.HashMap([])
  seed_spawn_column(
    world, chunk_map, dirty_lights, loaded_columns, initial_chunk, chunk_min_y, chunk_max_y,
    spawn_chunk_x, spawn_chunk_z,
  )
  let light_cache = @level.LightCache::new(
    chunk_size,
    world.min_y(),
    world.max_y(),
  )
  light_cache.update_column(chunk_map, spawn_chunk_x, spawn_chunk_z)
  let runtime = {
    world,
    chunk_map,
    chunk_size,
    chunk_min_y,
    chunk_max_y,
    render_distance: render_distance.clamp(
      min=MIN_RENDER_DISTANCE,
      max=MAX_RENDER_DISTANCE,
    ),
    section_size: normalized_section_size,
    sections_per_axis: chunk_size / normalized_section_size,
    generation_budget: if generation_budget < 1 {
      1
    } else {
      generation_budget
    },
    generation_work_budget: if generation_work_budget < 1 {
      1
    } else {
      generation_work_budget
    },
    mesh_budget: if mesh_budget < 1 {
      1
    } else {
      mesh_budget
    },
    streaming: ColumnScheduler::new(loaded_columns),
    meshes: SectionMeshes::new(world.min_y(), world.max_y()),
    lighting: ChunkLighting::new(
      light_cache, dirty_lights, normalized_section_size,
    ),
    edits: BlockEdits::new(),
    edit_revision: 0,
  }
  runtime.mark_column_chunks_dirty(spawn_chunk_x, spawn_chunk_z)
  runtime
}

///|
/// The browser caps a step at 50 ms, so even diagonal sprinting spans at
/// most four columns. Hazard probes include the positive body edges.
pub fn ChunkRuntime::prepare_collision_columns(
  self : ChunkRuntime,
  x : Double,
  z : Double,
  radius : Double,
) -> Unit {
  let size = self.chunk_size.to_double()
  fn column(coord : Double) -> Int32 {
    (coord / size).floor().to_int()
  }
  self.streaming.collision_columns.clear()
  for cx in column(x - radius)..<=column(x + radius) {
    for cz in column(z - radius)..<=column(z + radius) {
      self.streaming.collision_columns.push(self.ensure_column(cx, cz))
    }
  }
}

///|
/// Synchronous reads for movement and multi-cell edits must finish the same
/// pending generation job, without changing the desired render distance.
fn ChunkRuntime::ensure_column(self : ChunkRuntime, cx : Int32, cz : Int32) -> String {
  let key = @level.chunk_column_key_by_chunk_xz(cx, cz)
  guard !self.streaming.loaded_columns.contains(key) else { return key }
  let chunks = match self.streaming.active_column {
    Some(job) if job.column_key() == key => {
      self.streaming.active_column = None
      job.finish()
    }
    _ => self.world.generate_chunk_column(cx, cz)
  }
  ignore(self.publish_generated_column(key, chunks))
  key
}

///|
/// A loaded column's highest non-air voxel, independent of the mesh window.
pub fn ChunkRuntime::surface_y(
  self : ChunkRuntime,
  wx : Int32,
  wz : Int32,
) -> Int32? {
  self.lighting.light_cache.surface_y(@level.BlockAddress::new(self.chunk_size, wx, 0, wz))
}

///|
pub fn ChunkRuntime::render_distance(self : ChunkRuntime) -> Int32 {
  self.render_distance
}

///|
/// Change the desired column radius and force scheduling to refresh next tick.
pub fn ChunkRuntime::set_render_distance(
  self : ChunkRuntime,
  render_distance : Int32,
) -> Unit {
  let normalized = render_distance.clamp(
    min=MIN_RENDER_DISTANCE,
    max=MAX_RENDER_DISTANCE,
  )
  guard normalized != self.render_distance else { () }
  self.render_distance = normalized
  self.streaming.has_desired_center = false
}

///|
pub fn ChunkRuntime::chunk_map(
  self : ChunkRuntime,
) -> @hashmap.HashMap[String, Array[UInt32]] {
  self.chunk_map
}
