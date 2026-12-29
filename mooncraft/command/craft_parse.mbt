///|
priv struct CraftOrder {
  recipe : CraftRecipe
  batches : Int32
}

///|
fn parse_craft_order(tokens : Array[StringView]) -> Result[CraftOrder, String] {
  let (output, count) = match tokens {
    [_, output] => (output, None)
    [_, output, count] => (output, Some(count))
    _ => return Err(CRAFT_USAGE)
  }
  guard craft_recipes.get_from_string(output) is Some(recipe) else {
    return Err("Unknown recipe: \{output}. Type /craft to list recipes.")
  }
  let batches = match count {
    None => 1
    Some(token) =>
      @schema.clamp_int(token, 1, @player.HOTBAR_STACK_LIMIT) catch {
        _ =>
          return Err(
            "Batches must be an integer from 1 to \{@player.HOTBAR_STACK_LIMIT}\n\{CRAFT_USAGE}",
          )
      }
  }
  Ok({ recipe, batches, })
}
