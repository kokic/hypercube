///|
const REGION_FILL : String = "fill"

///|
const REGION_OUTLINE : String = "outline"

///|
const REGION_REPLACE : String = "replace"

///|
priv enum RegionMode {
  Fill
  Outline
  Replace(@schema.InternalID)
}

///|
/// Both corners are inclusive, ordered per axis and inside the editable canvas.
priv struct RegionEdit {
  min_x : Int32
  min_y : Int32
  min_z : Int32
  max_x : Int32
  max_y : Int32
  max_z : Int32
  mode : RegionMode
  target : @schema.InternalID
}

///|
fn region_usage(cmd : StringView) -> String {
  let corners = "x1 y1 z1 x2 y2 z2"
  "Usage: \{cmd} <\{REGION_FILL} | \{REGION_OUTLINE}> \{corners} <block>\n       \{cmd} \{REGION_REPLACE} \{corners} <source> <target>"
}

///|
fn region_command(
  player : @player.PlayerRuntime,
  chunk : @chunk.ChunkRuntime,
  s : ParseScope,
) -> String raise CommandError {
  guard chunk.world.world_type() is @level.WorldType::Design else {
    raise CommandError::DesignOnly
  }
  let changed = parse_region(s).apply(player, chunk)
  if changed == 1 {
    "Changed 1 block"
  } else {
    "Changed \{changed} blocks"
  }
}
