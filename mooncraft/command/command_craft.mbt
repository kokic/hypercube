///|
const CRAFT_USAGE = "Usage: /craft <output> [batches]"

///|
fn craft_command(
  player : @player.PlayerRuntime,
  tokens : Array[StringView],
) -> Result[String, String] {
  if tokens is [_] {
    // Chat opens at the bottom; keep the first Tab choices near the usage hint.
    let recipes = craft_recipes
      .values()
      .to_array()
      .rev_iter()
      .map(recipe => {
        let { material, product, } = recipe
        "\{material.count} \{material.name} -> \{product.count} \{product.name}"
      })
    let list = recipes.join("\n")
    return Ok("\{list}\n\{CRAFT_USAGE}")
  }
  let order = match parse_craft_order(tokens) {
    Ok(order) => order
    Err(message) => return Err(message)
  }
  guard player.inventory_snapshot().game_mode == "survival" else {
    return Err("Crafting requires survival mode")
  }
  guard !player.vitals().dead else { return Err("Respawn before crafting") }
  craft_transaction(player.inventory, order)
}
