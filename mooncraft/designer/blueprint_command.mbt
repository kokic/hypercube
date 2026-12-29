///|
/// `rotation` is in quarter turns, as consumed by `place_blueprint`.
pub struct BlueprintCommand {
  kind : String
  name : String
  rotation : Int32
  mirror : Bool
}

///|
/// `/open [name] [0|90|180|270] [mirror]` or `/save [name]`.
/// Use `~` to skip the name or rotation without reserving numeric file names.
pub fn parse_blueprint_command(text : String) -> BlueprintCommand? {
  let tokens = text.trim().split(" ").filter(t => !t.is_empty()).to_array()
  let (kind, name, angle, mirror) = match tokens {
    ["/open", name, angle, "mirror"] => ("open", name, angle, true)
    ["/open", name, angle] => ("open", name, angle, false)
    ["/open", name] => ("open", name, "0", false)
    ["/open"] => ("open", "", "0", false)
    ["/save"] => ("save", "", "0", false)
    ["/save", name] => ("save", name, "0", false)
    _ => return None
  }
  let rotation = match angle {
    "0" | "~" => 0
    "90" => 1
    "180" => 2
    "270" => 3
    _ => return None
  }
  let name = if kind == "open" && name == "~" { "" } else { name.to_owned() }
  Some({ kind, name, rotation, mirror, })
}
