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
  let base_id = @schema.encode_variant(@schema.decode_block_id(v), 0)
  guard @block.lookup_by_internal_id(base_id) is Some(base) else { None }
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
fn export_design_world(chunk : @chunk.ChunkRuntime, name : String) -> String {
  let chunk_map = chunk.design_canvas_chunks()
  let size = chunk.chunk_size
  let min = @level.design_canvas_min
  let max = @level.design_canvas_max
  let bp = @designer.Blueprint::new(
    name,
    [max.x - min.x + 1, max.y - min.y + 1, max.z - min.z + 1],
    [0, 0, 0],
  )
  let palette_idx : @hashmap.HashMap[String, Int32] = @hashmap.HashMap([])
  for y in min.y..<=max.y {
    for z in min.z..<=max.z {
      for x in min.x..<=max.x {
        guard block_label_at(chunk_map, size, x, y, z) is Some(label) else {
          continue
        }
        let index = palette_index_for(palette_idx, bp.palette, label)
        bp.set_cell(x - min.x, y - min.y, z - min.z, index)
      }
    }
  }
  guard !bp.palette.is_empty() else { return "" }
  let trimmed = bp.trim_empty()
  // The anchor is the blueprint's minimum corner, so loading at (wx, wy, wz)
  // aligns that corner to the requested world position.
  trimmed.anchor[0] = 0
  trimmed.anchor[1] = 0
  trimmed.anchor[2] = 0
  trimmed.encode()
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
  for (x, y, z, id) in writes {
    guard chunk.world.can_edit_block(x, y, z) else {
      if design {
        return Err("Blueprint extends outside the design canvas")
      }
      return Err("Blueprint extends outside the world height")
    }
    if design && id == @schema.AIR_ID {
      return Err("Invalid blueprint air block")
    }
    guard chunk.chunk_map.contains(@level.chunk_key_by_block_xyz(x, y, z)) else {
      return Err("Blueprint extends into unloaded chunks")
    }
  }
  // Reset and synchronous writes preserve both edit bounds and chunk residency.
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
  let min = @level.design_canvas_min
  let max = @level.design_canvas_max
  for y in min.y..<=max.y {
    for z in min.z..<=max.z {
      for x in min.x..<=max.x {
        ignore(
          @level.set_block_id(
            chunk.world, chunk_map, size, x, y, z, @schema.AIR_ID,
          ),
        )
      }
    }
  }
  chunk.invalidate_loaded_sections()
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
