///|
/// The palette label ("name" or "name:state") of the block at (wx, wy, wz),
/// or `None` for air, missing, or unregistered blocks.
fn block_label_at(
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> String? {
  guard @level.get_block_id(chunk_map, size, wx, wy, wz) is Some(v) else {
    None
  }
  guard v != @schema.AIR_ID else { None }
  guard @block.lookup_by_internal_id(@schema.decode_block_id(v) * 256)
    is Some(base) else {
    None
  }
  let state = @schema.decode_state(v)
  if state == 0U {
    Some(base.name)
  } else {
    Some("\{base.name}:\{state}")
  }
}

///|
/// The palette index for `label`, inserting it when first seen.
fn palette_index_for(
  palette_idx : @hashmap.HashMap[String, Int32],
  palette : Array[String],
  label : String,
) -> Int32 {
  match palette_idx.get(label) {
    Some(i) => i
    None => {
      let i = palette.length()
      palette.push(label)
      palette_idx[label] = i
      i
    }
  }
}

///|
/// Capture a world region into a blueprint. `floor_y` marks a layer that is
/// excluded from the result (the design canvas ground). Air cells become `-1`;
/// the bounding box is trimmed and the anchor set to the region minimum corner.
pub fn capture_design_world(
  name : String,
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  min_x : Int32,
  min_y : Int32,
  min_z : Int32,
  max_x : Int32,
  max_y : Int32,
  max_z : Int32,
  floor_y : Int32,
) -> @designer.Blueprint {
  let width = max_x - min_x + 1
  let height = max_y - min_y + 1
  let depth = max_z - min_z + 1
  let palette_idx : @hashmap.HashMap[String, Int32] = @hashmap.HashMap([])
  let palette : Array[String] = []
  let entries = Array::make(width * height * depth, -1)
  for wy in min_y..<=max_y {
    guard wy != floor_y else { continue }
    for wz in min_z..<=max_z {
      for wx in min_x..<=max_x {
        let lx = wx - min_x
        let ly = wy - min_y
        let lz = wz - min_z
        let linear = (ly * depth + lz) * width + lx
        guard block_label_at(chunk_map, size, wx, wy, wz) is Some(label) else {
          continue
        }
        entries[linear] = palette_index_for(palette_idx, palette, label)
      }
    }
  }
  let bp = @designer.Blueprint::new(
    name,
    [width, height, depth],
    [0, 0, 0],
    palette~,
  )
  for i in 0..<entries.length() {
    if entries[i] >= 0 {
      bp.cells[i] = entries[i]
    }
  }
  let trimmed = bp.trim_empty()
  // The anchor is the blueprint's minimum corner, so loading at (wx, wy, wz)
  // aligns that corner to the requested world position.
  trimmed.anchor[0] = 0
  trimmed.anchor[1] = 0
  trimmed.anchor[2] = 0
  trimmed
}

///|
/// Resolve the entire placement before changing any block or discarding edits.
pub fn load_blueprint_into_world(
  chunk : @chunk.ChunkRuntime,
  text : String,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  rotation~ : Int32 = 0,
  mirror~ : Bool = false,
  replace_canvas~ : Bool = false,
) -> Result[Unit, String] {
  let writes = []
  let placement = @designer.place_blueprint_text(
    (x, y, z, id) => writes.push((x, y, z, id)),
    text,
    wx,
    wy,
    wz,
    rotation~,
    mirror~,
  )
  if placement is Err(_) {
    return placement
  }
  guard !writes.is_empty() else { Err("Blueprint is empty") }
  let design = chunk.world.world_type() is @level.WorldType::Design
  let half_x = @level.DESIGN_WORLD_X_SIZE / 2
  let half_z = @level.DESIGN_WORLD_Z_SIZE / 2
  for (x, y, z, id) in writes {
    if design {
      guard x >= -half_x &&
        x < half_x &&
        z >= -half_z &&
        z < half_z &&
        y > @level.DESIGN_MIN_Y &&
        y <= @level.DESIGN_MAX_Y else {
        return Err("Blueprint extends outside the design canvas")
      }
      guard id != @schema.AIR_ID else {
        return Err("Invalid blueprint air block")
      }
    }
    guard chunk.chunk_map.contains(@level.chunk_key_by_block_xyz(x, y, z)) else {
      return Err("Blueprint extends into unloaded chunks")
    }
  }
  // Neither reset nor synchronous writes change chunk residency, the only
  // condition under which set_block can fail.
  if replace_canvas {
    reset_design_world(chunk)
  }
  for (x, y, z, id) in writes {
    ignore(chunk.set_block(x, y, z, id))
  }
  Ok(())
}

///|
/// Clear every design-world block except the grass floor layer, then rebuild
/// the resident meshes and lighting for the whole canvas.
pub fn reset_design_world(chunk : @chunk.ChunkRuntime) -> Unit {
  guard chunk.world.world_type() is @level.WorldType::Design else { return }
  chunk.clear_block_edits()
  let chunk_map = chunk.chunk_map()
  let size = chunk.chunk_size
  let half_x = @level.DESIGN_WORLD_X_SIZE / 2
  let half_z = @level.DESIGN_WORLD_Z_SIZE / 2
  for wy in @level.DESIGN_MIN_Y..<=@level.DESIGN_MAX_Y {
    guard wy != @level.DESIGN_MIN_Y else { continue }
    for wz in -half_z..<half_z {
      for wx in -half_x..<half_x {
        ignore(@level.set_block_id(chunk_map, size, wx, wy, wz, @schema.AIR_ID))
      }
    }
  }
  chunk.invalidate_loaded_sections()
}

///|
fn export_design_world(chunk : @chunk.ChunkRuntime, name : String) -> String {
  let half_x = @level.DESIGN_WORLD_X_SIZE / 2
  let half_z = @level.DESIGN_WORLD_Z_SIZE / 2
  let blueprint = capture_design_world(
    name,
    chunk.design_canvas_chunks(),
    chunk.chunk_size,
    -half_x,
    @level.DESIGN_MIN_Y,
    -half_z,
    half_x - 1,
    @level.DESIGN_MAX_Y,
    half_z - 1,
    @level.DESIGN_MIN_Y,
  )
  // Capture adds a palette entry only when it records a non-floor cell.
  guard !blueprint.palette.is_empty() else { return "" }
  blueprint.encode()
}

///|
/// Only a design session owns the whole canvas that /save writes back.
fn blueprint_exporter(
  mode : LaunchMode,
  chunk : @chunk.ChunkRuntime,
) -> ((String) -> String)? {
  match (mode, chunk.world.world_type()) {
    (LaunchMode::Design, @level.WorldType::Design) =>
      Some(name => export_design_world(chunk, name))
    _ => None
  }
}

///|
pub fn register_designer_api(game : GameRuntime, mode : LaunchMode) -> Unit {
  @ffi.cast_global_set(
    "mcParseBlueprintCommand", @designer.parse_blueprint_command,
  )
  @ffi.cast_global_set(
    "mcExportBlueprint",
    blueprint_exporter(mode, game.chunk_runtime),
  )
  @ffi.cast_global_set("mcOpenBlueprint", (
    text : String,
    rotation : Int32,
    mirror : Bool,
  ) => FlattenResult::from(game.open_blueprint(text, rotation, mirror)))
}

///|
fn GameRuntime::open_blueprint(
  self : GameRuntime,
  text : String,
  rotation : Int32,
  mirror : Bool,
) -> Result[String, String] {
  guard self.raycast(
      self.player_camera(),
      distance=BLUEPRINT_PLACEMENT_DISTANCE,
    )
    is Some(hit) &&
    !hit.prev.is_null() else {
    Err("No block in sight for placement")
  }
  let target : Array[Int32] = hit.prev.cast_to()
  load_blueprint_into_world(
    self.chunk_runtime,
    text,
    target[0],
    target[1],
    target[2],
    rotation~,
    mirror~,
    replace_canvas=true,
  ).map(_ => "Opened blueprint")
}
