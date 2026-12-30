///|
priv enum Command {
  Tp
  Time
  Weather
  Rd
  Summon
  Animate
  Build
  Craft
  Region
  Noise
  Heal
  Damage
  Gamemode
  Kill
  Respawn
}

///|
let commands : Map[String, Command] = {
  "/tp": Tp,
  "/time": Time,
  "/weather": Weather,
  "/rd": Rd,
  "/summon": Summon,
  "/animate": Animate,
  "/build": Build,
  "/craft": Craft,
  "/region": Region,
  "/noise": Noise,
  "/heal": Heal,
  "/damage": Damage,
  "/gamemode": Gamemode,
  "/kill": Kill,
  "/respawn": Respawn,
}

///|
fn noise_usage(cmd : StringView) -> String {
  "Usage: \{cmd} [seed : uint := random] [size : [1, \{NOISE_MAX_SIZE}] := \{NOISE_DEFAULT_SIZE}] [frequency : [\{NOISE_MIN_FREQUENCY}, \{NOISE_MAX_FREQUENCY}] := \{NOISE_DEFAULT_FREQUENCY}] [octaves : [1, \{NOISE_MAX_OCTAVES}] := \{NOISE_DEFAULT_OCTAVES}] [amplitude : (0, \{NOISE_MAX_AMPLITUDE}] := \{NOISE_DEFAULT_AMPLITUDE}] [soil_depth : [\{NOISE_MIN_SOIL_DEPTH}, \{NOISE_MAX_SOIL_DEPTH}] := \{NOISE_DEFAULT_SOIL_DEPTH}]"
}

///|
/// Dispatch a chat command to its named handler.
pub fn execute_command(
  player : @player.PlayerRuntime,
  chunk : @chunk.ChunkRuntime,
  world : @level.World,
  mob_runtime : @mob.MobRuntime,
  input : String,
) -> Result[String, String] {
  let tokens = command_tokens(input.trim())
  guard tokens is [cmd, ..] else {
    return Err(Show::to_string(CommandError::EmptyCommand))
  }
  match commands.get_from_string(cmd) {
    Some(Tp) =>
      parse(tokens, "Usage: \{cmd} <x> <y> <z>", s => tp_command(player, s))
    Some(Time) => parse(tokens, time_usage(cmd), s => time_command(world, s))
    Some(Weather) => weather_command(player, world, tokens)
    Some(Rd) =>
      parse(
        tokens,
        "Usage: \{cmd} <distance: \{@chunk.MIN_RENDER_DISTANCE}..\{@chunk.MAX_RENDER_DISTANCE}>",
        s => rd_command(chunk, s),
      )
    Some(Summon) => {
      let position = player.crosshair_block(
        chunk_size=chunk.chunk_size,
        chunk_map=chunk.chunk_map(),
      )
      summon_command(mob_runtime, tokens, position~, yaw=player.yaw())
    }
    Some(Animate) => animate_command(mob_runtime, tokens)
    Some(Build) =>
      parse(tokens, "Usage: \{cmd} <\{build_types.keys().join(" | ")}>", s => {
        build_command(player, chunk, world, s)
      })
    Some(Craft) => craft_command(player, tokens)
    Some(Region) =>
      parse(tokens, region_usage(cmd), s => region_command(player, chunk, s))
    Some(Noise) =>
      parse(tokens, noise_usage(cmd), s => noise_command(player, chunk, s))
    Some(Heal) =>
      parse(tokens, "Usage: \{cmd} [amount]", s => heal_command(player, s))
    Some(Damage) =>
      parse(tokens, "Usage: \{cmd} [amount]", s => damage_command(player, s))
    Some(Gamemode) =>
      parse(tokens, "Usage: \{cmd} <\{gamemode_arguments.join(" | ")}>", s => {
        gamemode_command(player, s)
      })
    Some(Kill) if tokens.length() == 1 => {
      ignore(player.kill())
      Ok("Killed player")
    }
    Some(Respawn) if tokens.length() == 1 => chunk.respawn_player(player)
    Some(Kill | Respawn) | None =>
      Err(Show::to_string(CommandError::UnknownCommand(cmd.to_owned())))
  }
}

///|
fn tp_command(
  player : @player.PlayerRuntime,
  s : ParseScope,
) -> String raise CommandError {
  let x = s.take_double()
  let y = s.take_double()
  let z = s.take_double()
  ignore(player.teleport(x, y, z))
  "Teleported to \{x}, \{y}, \{z}"
}

///|
fn rd_command(
  chunk : @chunk.ChunkRuntime,
  s : ParseScope,
) -> String raise CommandError {
  let d = s.take_int(
    min=Some(@chunk.MIN_RENDER_DISTANCE),
    max=Some(@chunk.MAX_RENDER_DISTANCE),
  )
  chunk.set_render_distance(d)
  "Render distance set to \{d}"
}

///|
/// Fallen logs and the noise plane start on the hit layer. On the protected
/// floor, anchor them to the first editable row without clipping any deltas.
fn surface_edit_origin(
  world : @level.World,
  hit : @schema.BlockPos,
) -> @schema.BlockPos {
  if world.world_type() is @level.WorldType::Design &&
    hit.y == @level.design_surface_height() {
    @schema.BlockPos(hit.x, @level.design_canvas_min.y, hit.z)
  } else {
    hit
  }
}

///|
fn apply_writes(
  player : @player.PlayerRuntime,
  chunk : @chunk.ChunkRuntime,
  writes : Array[@chunk.BlockWrite],
  area_error : CommandError,
) -> Unit raise CommandError {
  match chunk.apply_block_writes(writes, player) {
    Ok(_) => ()
    Err(Obstructed(_)) => raise CommandError::Obstructed
    Err(@chunk.BlockEditError::OccupiedContainer) => raise CommandError::OccupiedContainer
    Err(Door(error)) => raise CommandError::Door(error)
    Err(UnsupportedLantern) => raise CommandError::UnsupportedLantern
    Err(UnsupportedTorch) => raise CommandError::UnsupportedTorch
    Err(UnsupportedWallMount) => raise CommandError::UnsupportedWallMount
    Err(UnsupportedWheat) => raise CommandError::UnsupportedWheat
    Err(OutsideWorld | Unloaded) => raise area_error
  }
}

///|
fn build_command(
  player : @player.PlayerRuntime,
  chunk : @chunk.ChunkRuntime,
  world : @level.World,
  s : ParseScope,
) -> String raise CommandError {
  guard BuildType::from_name(s.take_string()) is Some(build_type) else {
    raise CommandError::InvalidBuildingType
  }
  let position = player.crosshair_block(
    chunk_size=chunk.chunk_size,
    chunk_map=chunk.chunk_map(),
  )
  guard position is Some(hit) else { raise CommandError::NoBlockInSight }
  let position = match build_type {
    FallenOak => surface_edit_origin(world, hit)
    Oak | Cactus | NetherSpire => hit
  }
  let writes = build_writes(
    world.seed,
    build_type,
    position.x,
    position.y,
    position.z,
  )
  apply_writes(player, chunk, writes, CommandError::UnloadedStructure)
  "Built structure"
}

///|
fn noise_command(
  player : @player.PlayerRuntime,
  chunk : @chunk.ChunkRuntime,
  s : ParseScope,
) -> String raise CommandError {
  let seed = s.take_uint(default=Some(@env.now().to_uint()))
  let size = s.take_int(
    min=Some(1),
    max=Some(NOISE_MAX_SIZE),
    default=Some(NOISE_DEFAULT_SIZE),
  )
  let frequency = s.take_double(
    min=Some(NOISE_MIN_FREQUENCY),
    max=Some(NOISE_MAX_FREQUENCY),
    default=Some(NOISE_DEFAULT_FREQUENCY),
  )
  let octaves = s.take_int(
    min=Some(1),
    max=Some(NOISE_MAX_OCTAVES),
    default=Some(NOISE_DEFAULT_OCTAVES),
  )
  let amplitude = s.take_double(
    min=Some(NOISE_MIN_FREQUENCY),
    max=Some(NOISE_MAX_AMPLITUDE),
    default=Some(NOISE_DEFAULT_AMPLITUDE),
  )
  let soil_depth = s.take_int(
    min=Some(NOISE_MIN_SOIL_DEPTH),
    max=Some(NOISE_MAX_SOIL_DEPTH),
    default=Some(NOISE_DEFAULT_SOIL_DEPTH),
  )
  let target = player
    .crosshair_block(chunk_size=chunk.chunk_size, chunk_map=chunk.chunk_map())
    .map(hit => NoiseTarget::{
      position: surface_edit_origin(chunk.world, hit),
      seed,
      size,
      frequency,
      octaves,
      amplitude,
      soil_depth,
    })
  guard target is Some(target) else { raise CommandError::NoBlockInSight }
  let writes = noise_writes(chunk, target)
  guard !writes.is_empty() else { return "Changed 0 blocks" }
  apply_writes(player, chunk, writes, CommandError::UnloadedTerrain)
  "\{target.size}x\{target.size} noise terrain placed at (\{target.center_x()}, \{target.position.y}, \{target.center_z()})"
}
