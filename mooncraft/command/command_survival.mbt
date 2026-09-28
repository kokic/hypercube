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
fn gamemode_command(
  player : @player.PlayerRuntime,
  s : ParseScope,
) -> String raise CommandError {
  let mode = s.take_string()
  guard mode == "creative" || mode == "survival" || mode == "spectator" else {
    raise CommandError::InvalidGameMode
  }
  ignore(player.set_game_mode(mode))
  "Game mode set to \{mode}"
}
