///|
const WEATHER_QUERY : String = "query"

///|
let weather_choices : FixedArray[@level.Weather] = [Clear, Rain, Snow]

///|
fn weather_name(weather : @level.Weather) -> String {
  match weather {
    Clear => "clear"
    Rain => "rain"
    Snow => "snow"
  }
}

///|
fn weather_actions() -> Iter[String] {
  weather_choices
  .iter()
  .map(weather_name)
  .concat(Iter::singleton(WEATHER_QUERY))
}

///|
fn weather_command(
  world : @level.World,
  tokens : Array[StringView],
) -> Result[String, String] {
  let usage = "Usage: \{tokens[0]} <\{weather_actions().join(" | ")}>"
  parse(tokens, usage, s => {
    let action = s.take_string()
    guard s.tokens.length() == 2 else {
      raise CommandError::Argument(
        Failure::Failure("Invalid weather arguments"),
      )
    }
    if action == WEATHER_QUERY {
      return "Weather: \{weather_name(world.weather())}"
    }
    guard weather_choices.iter().find_first(w => weather_name(w) == action)
      is Some(weather) else {
      raise CommandError::Argument(Failure::Failure("Unknown weather"))
    }
    world.set_weather(weather)
    "Weather set to \{action}"
  })
}
