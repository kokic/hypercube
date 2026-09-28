///|
/// Internal command failures. Text is produced only at the command boundary.
priv suberror CommandError {
  Argument(Error)
  InvalidUsage(Error, String)
  MissingCommand(String)
  UnknownCommand(String)
  EmptyCommand
  InvalidBuildingType
  NoBlockInSight
  UnloadedStructure
  UnloadedTerrain
  InvalidGameMode
  UnsupportedMob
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
    NoBlockInSight => "No block in sight"
    UnloadedStructure => "Structure extends into an unloaded chunk"
    UnloadedTerrain => "extends into an unloaded chunk"
    InvalidGameMode => "Game mode must be creative, survival, or spectator"
    UnsupportedMob => "Entity type must be a supported mob"
    DuplicateEntity => "An entity with that id already exists"
  }
}
