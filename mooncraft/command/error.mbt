///|
/// Internal command failures. Text is produced only at the command boundary.
priv suberror CommandError {
  Argument(Error)
  InvalidUsage(Error, String)
  MissingCommand(String)
  UnknownCommand(String)
  EmptyCommand
  InvalidBuildingType
  DesignOnly
  UnknownBlock(String)
  RegionTooLarge
  UnloadedRegion
  OccupiedContainer
  Obstructed
  Door(@chunk.DoorEditError)
  UnsupportedLantern
  UnsupportedTorch
  UnsupportedWallMount
  UnsupportedWheat
  NoBlockInSight
  UnloadedStructure
  UnloadedTerrain
  TerrainHitsBedrock
  InvalidGameMode
  UnsupportedMob
  MobMoving(String)
  DuplicateEntity
}

///|
impl Show for CommandError with fn to_string(self) {
  match self {
    Argument(error) => error.to_string()
    InvalidUsage(error, usage) => "\{error}\n\{usage}"
    MissingCommand(usage) => usage
    UnknownCommand(command) => "Unknown command: \{command}"
    EmptyCommand => "Command cannot be empty"
    InvalidBuildingType => "Invalid building type"
    DesignOnly => "Region editing is only available in a design world"
    UnknownBlock(name) => "Unknown block: \{name}"
    RegionTooLarge => "Region exceeds the limit of \{REGION_MAX_VOLUME} blocks"
    UnloadedRegion => "Region extends into an unloaded chunk"
    OccupiedContainer => @chunk.OCCUPIED_CONTAINER_HINT
    Obstructed => "Move clear of the edit first; no blocks changed"
    Door(error) => error.to_string()
    UnsupportedLantern => @chunk.LANTERN_SUPPORT_HINT
    UnsupportedTorch => @chunk.TORCH_SUPPORT_HINT
    UnsupportedWallMount => @chunk.WALL_MOUNT_SUPPORT_HINT
    UnsupportedWheat => @chunk.WHEAT_SUPPORT_HINT
    NoBlockInSight => "No block in sight"
    UnloadedStructure =>
      "Structure extends outside the editable area or into an unloaded chunk"
    UnloadedTerrain =>
      "Terrain extends outside the editable area or into an unloaded chunk"
    TerrainHitsBedrock => "Terrain would replace bedrock; no blocks changed"
    InvalidGameMode => {
      let modes = gamemode_arguments
      let last = modes.length() - 1
      "Game mode must be \{modes[:last].join(", ")}, or \{modes[last]}"
    }
    UnsupportedMob => "Entity type must be a supported mob"
    MobMoving(id) => "Wait for \{id} to stop moving before playing an action"
    DuplicateEntity => "An entity with that id already exists"
  }
}
