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
  let { material, product, } = order.recipe
  match player.craft(material, product, order.batches) {
    SurvivalOnly => Err("Crafting requires survival mode")
    MustRespawn => Err("Respawn before crafting")
    MissingMaterial(missing) => Err("Missing \{missing} x \{material.name}")
    NotEnoughSpace(amount) =>
      Err("Not enough hotbar space for \{amount} x \{product.name}")
    Crafted(amount) => Ok("Crafted \{amount} x \{product.name}")
  }
}
