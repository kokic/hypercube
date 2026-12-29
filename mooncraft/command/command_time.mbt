///|
const TIME_QUERY : String = "query"

///|
const TIME_SET : String = "set"

///|
const TIME_ADD : String = "add"

///|
let time_presets : Map[String, Int32] = {
  "sunrise": 0,
  "day": @level.DAY_TICKS / 24,
  "noon": @level.DAY_TICKS / 4,
  "sunset": @level.DAY_TICKS / 2,
  "night": @level.DAY_TICKS * 13 / 24,
  "midnight": @level.DAY_TICKS * 3 / 4,
}

///|
fn parse_time_ticks(value : StringView) -> Int32 raise {
  match time_presets.get_from_string(value) {
    Some(ticks) => ticks
    None => @schema.clamp_int(value, 0, @level.DAY_TICKS - 1)
  }
}

///|
fn time_usage(cmd : StringView) -> String {
  "Usage: \{cmd} \{TIME_QUERY} | \{cmd} \{TIME_SET} <\{time_presets.keys().join(" | ")} | 0..\{@level.DAY_TICKS - 1}> | \{cmd} \{TIME_ADD} <ticks>"
}

///|
fn time_command(world : @level.World, s : ParseScope) -> String raise CommandError {
  let action = s.take_string()
  let ticks = match (action, s.tokens.length() - s.pos) {
    (TIME_QUERY, 0) => return "Time: \{world.day_ticks().to_int()} ticks"
    (TIME_SET, 1) => s.take_argument(None, parse_time_ticks).to_double()
    (TIME_ADD, 1) => world.day_ticks() + s.take_int().to_double()
    _ => raise CommandError::Argument(Failure::Failure("Invalid time arguments"))
  }
  world.set_day_ticks(ticks)
  "Time set to \{world.day_ticks().to_int()} ticks"
}
