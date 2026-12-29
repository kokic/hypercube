///|
fn command_tokens(text : StringView) -> Array[StringView] {
  text.split(" ").filter(t => !t.is_empty()).to_array()
}

///|
priv struct ParseScope {
  tokens : Array[StringView]
  mut pos : Int32
}

///|
fn ParseScope::new(tokens : Array[StringView]) -> ParseScope {
  { tokens, pos: 1, }
}

///|
/// Consume one argument and translate parser failures at this boundary.
fn[T] ParseScope::take_argument(
  self : ParseScope,
  default : T?,
  parse : (StringView) -> T raise,
) -> T raise CommandError {
  try {
    guard self.pos < self.tokens.length() else {
      guard default is Some(value) else { fail("parse error") }
      return value
    }
    let token = self.tokens[self.pos]
    self.pos = self.pos + 1
    if token == "~" {
      guard default is Some(value) else { fail("parse error") }
      return value
    }
    parse(token)
  } catch {
    error => raise CommandError::Argument(error)
  }
}

///|
fn ParseScope::take_string(
  self : ParseScope,
  default~ : String? = None,
) -> String raise CommandError {
  self.take_argument(default, token => token.to_owned())
}

///|
fn ParseScope::take_double(
  self : ParseScope,
  min~ : Double? = None,
  max~ : Double? = None,
  default~ : Double? = None,
) -> Double raise CommandError {
  self.take_argument(default, token => @schema.query_double(token, min, max))
}

///|
fn ParseScope::take_int(
  self : ParseScope,
  min~ : Int32? = None,
  max~ : Int32? = None,
  default~ : Int32? = None,
) -> Int32 raise CommandError {
  self.take_argument(default, token => @schema.query_int(token, min, max))
}

///|
fn ParseScope::take_uint(
  self : ParseScope,
  min~ : UInt32? = None,
  max~ : UInt32? = None,
  default~ : UInt32? = None,
) -> UInt32 raise CommandError {
  self.take_argument(default, token => @schema.query_uint(token, min, max))
}

///|
fn parse(
  tokens : Array[StringView],
  usage : String,
  run : (ParseScope) -> String raise CommandError,
) -> Result[String, String] {
  guard tokens.length() >= 1 else {
    return Err(Show::to_string(CommandError::MissingCommand(usage)))
  }
  let scope = ParseScope::new(tokens)
  Ok(run(scope)) catch {
    CommandError::Argument(error) =>
      Err(Show::to_string(CommandError::InvalidUsage(error, usage)))
    error => Err(Show::to_string(error))
  }
}
