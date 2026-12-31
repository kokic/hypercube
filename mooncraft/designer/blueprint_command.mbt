///|
pub enum BlueprintCommand {
  Save(String)
  Open(String, BlueprintTransform)
}

///|
priv enum Rotation {
  R0
  R90
  R180
  R270
}

///|
struct BlueprintTransform {
  rotation : Rotation
  mirror : Bool
}

///|
/// `/open [name] [0|90|180|270] [mirror]` or `/save [name]`.
/// Use `~` to skip the name or rotation without reserving numeric file names.
pub fn parse_blueprint_command(text : String) -> BlueprintCommand? {
  fn open(name : StringView, angle : StringView, mirror : Bool) -> BlueprintCommand? {
    let rotation : Rotation = match angle {
      "0" | "~" => R0
      "90" => R90
      "180" => R180
      "270" => R270
      _ => return None
    }
    let name = if name == "~" { "" } else { name.to_owned() }
    Some(Open(name, { rotation, mirror }))
  }

  let tokens = text.trim().split(" ").filter(t => !t.is_empty()).to_array()
  match tokens {
    ["/save"] => Some(Save(""))
    ["/save", name] => Some(Save(name.to_owned()))
    ["/open"] => open("", "0", false)
    ["/open", name] => open(name, "0", false)
    ["/open", name, angle] => open(name, angle, false)
    ["/open", name, angle, "mirror"] => open(name, angle, true)
    _ => None
  }
}
