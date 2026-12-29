///|
fn heal_command(
  player : @player.PlayerRuntime,
  s : ParseScope,
) -> String raise CommandError {
  let amount = s.take_double(
    min=Some(0.0),
    max=Some(@player.MAX_HEALTH),
    default=Some(@player.MAX_HEALTH),
  )
  ignore(player.heal(amount))
  "Healed \{amount} health"
}

///|
fn damage_command(
  player : @player.PlayerRuntime,
  s : ParseScope,
) -> String raise CommandError {
  let amount = s.take_double(min=Some(0.0), default=Some(1.0))
  ignore(player.apply_damage(amount))
  "Dealt \{amount} damage"
}

///|
let gamemode_ids : Map[String, String] = { "0": "survival", "1": "creative" }

///|
let gamemode_arguments : ReadOnlyArray[String] = ReadOnlyArray::from_iter(
  @player.game_modes.iter().concat(gamemode_ids.keys()),
)

///|
fn gamemode_command(
  player : @player.PlayerRuntime,
  s : ParseScope,
) -> String raise CommandError {
  let arg = s.take_string()
  let mode = match gamemode_ids.get(arg) {
    Some(mode) => mode
    None if arg[:] =~ re"^[+\-]?[0-9]+$" => return ""
    None if @player.game_modes.contains(arg) => arg
    None => raise CommandError::InvalidGameMode
  }
  ignore(player.set_game_mode(mode))
  "Game mode set to \{mode}"
}
