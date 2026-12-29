///|
/// Complete only the final token, returning full drafts with the original spacing.
pub fn complete_command(
  mob_runtime : @mob.MobRuntime,
  input : String,
) -> Array[String] {
  let draft = input.trim_start()
  guard draft.has_prefix("/") else { return [] }
  let (choices, prefix) = match draft.rev_split_once(" ") {
    None => (commands.keys(), draft)
    Some((head, prefix)) => {
      let tokens = command_tokens(head)
      guard tokens is [cmd, ..] else { return [] }
      let choices = match (commands.get_from_string(cmd), tokens) {
        (Some(Animate), [_]) => mob_runtime.animation_targets()
        (Some(Animate), [_, id]) => {
          guard mob_runtime.animation_names(id.to_owned()) is Some(names) else {
            return []
          }
          names.concat(Iter::singleton(ANIMATE_AUTO))
        }
        (Some(Build), [_]) => build_types.keys()
        (Some(Craft), [_]) => craft_recipes.keys()
        (Some(Region), [_]) =>
          [REGION_FILL, REGION_OUTLINE, REGION_REPLACE].iter()
        (Some(Gamemode), [_]) => @player.game_modes.iter()
        (Some(Weather), [_]) => weather_actions()
        (Some(Time), [_]) => [TIME_QUERY, TIME_SET, TIME_ADD].iter()
        (Some(Time), [_, action]) if action == TIME_SET[:] =>
          time_presets.keys()
        _ => return []
      }
      (choices, prefix)
    }
  }
  let before = input[:input.length() - prefix.length()]
  choices
  .filter(choice => choice.has_prefix(prefix))
  .map(choice => "\{before}\{choice}")
  .to_array()
}
