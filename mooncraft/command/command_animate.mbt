///|
const ANIMATE_AUTO : String = "auto"

///|
fn animate_command(
  mob_runtime : @mob.MobRuntime,
  tokens : Array[StringView],
) -> Result[String, String] {
  let usage = "Usage: \{tokens[0]} <entity_id> <action | \{ANIMATE_AUTO}>"
  parse(tokens, usage, s => {
    guard s.tokens.length() == 3 else {
      raise CommandError::Argument(
        Failure::Failure("Expected an entity and an action"),
      )
    }
    let id = s.take_string()
    let action = match s.take_string() {
      ANIMATE_AUTO => None
      name => Some(name)
    }
    guard mob_runtime.play_animation(id, action) else {
      if mob_runtime.is_moving(id) {
        raise CommandError::MobMoving(id)
      }
      raise CommandError::Argument(Failure::Failure("Unknown entity or action"))
    }
    match action {
      Some(name) => "Playing \{name} once on \{id}"
      None => "Restored automatic animation for \{id}"
    }
  })
}
