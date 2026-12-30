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
fn GameRuntime::load_blueprint_into_world(
  self : GameRuntime,
  text : String,
  wx : Int32,
  wy : Int32,
  wz : Int32,
  rotation~ : Int32 = 0,
  mirror~ : Bool = false,
) -> Result[Unit, String] {
  let writes : Array[@chunk.BlockWrite] = []
  let placement = @designer.place_blueprint_text(
    (x, y, z, id) => writes.push({ x, y, z, id, }),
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
  let chunk = self.chunk_runtime
  let design = chunk.world.world_type() is @level.WorldType::Design
  let actor = self.player_interaction()
  for write in writes {
    let { x, y, z, id, } = write
    if design && id == @schema.AIR_ID {
      return Err("Invalid blueprint air block")
    }
    guard @block.lookup_by_internal_id(id) is Some(block) else { continue }
    match block.shape {
      Lantern if !actor.fits(id, x, y, z) => return Err("Move out of the lantern's way first")
      Ladder(_) if !actor.fits(id, x, y, z) => return Err("Move out of the ladder's way first")
      Stairs if !actor.fits(id, x, y, z) => return Err("Move clear of the stairs first")
      Door(_) if !actor.fits(id, x, y, z) => return Err("Move out of the doorway first")
      _ => ()
    }
  }
  match chunk.apply_block_writes(writes, replace_canvas=design) {
    Ok(_) => Ok(())
    Err(OutsideWorld) if design => Err("Blueprint extends outside the design canvas")
    Err(OutsideWorld) => Err("Blueprint extends outside the world height")
    Err(Unloaded) => Err("Blueprint extends into unloaded chunks")
    Err(OccupiedContainer) => Err(@chunk.OCCUPIED_CONTAINER_HINT)
    Err(Door(error)) => Err(error.to_string())
    Err(UnsupportedLantern) => Err(@chunk.LANTERN_SUPPORT_HINT)
    Err(UnsupportedLadder) => Err(@chunk.LADDER_SUPPORT_HINT)
    Err(UnsupportedWheat) => Err(@chunk.WHEAT_SUPPORT_HINT)
  }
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
    is Some(hit) else {
    Err("No block in sight for placement")
  }
  let target = hit.face.neighbor(hit.block)
  self.load_blueprint_into_world(
    text,
    target.x,
    target.y,
    target.z,
    rotation~,
    mirror~,
  ).map(_ => "Opened blueprint")
}
