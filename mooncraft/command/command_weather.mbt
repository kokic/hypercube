///|
const WEATHER_QUERY : String = "query"

///|
const WEATHER_AUTO : String = "auto"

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
  .concat([WEATHER_AUTO, WEATHER_QUERY].iter())
}

///|
fn weather_command(
  player : @player.PlayerRuntime,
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
    match action {
      WEATHER_AUTO => world.use_natural_weather()
      WEATHER_QUERY => ()
      _ => {
        guard weather_choices.iter().find_first(w => weather_name(w) == action)
          is Some(weather) else {
          raise CommandError::Argument(Failure::Failure("Unknown weather"))
        }
        world.set_weather(weather)
        return "Weather set to \{action}"
      }
    }
    let position = player.position()
    let weather = world.weather_at(
      position[0].floor().to_int(),
      position[1].floor().to_int(),
      position[2].floor().to_int(),
    )
    let mode = if world.is_natural_weather() { "natural" } else { "manual" }
    "Local weather: \{weather_name(weather)} (\{mode})"
  })
}
