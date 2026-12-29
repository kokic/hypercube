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
        let source = material.target.name()
        let output = product.target.name()
        "\{material.count} \{source} -> \{product.count} \{output}"
      })
    let list = recipes.join("\n")
    return Ok("\{list}\n\{CRAFT_USAGE}")
  }
  let order = match parse_craft_order(tokens) {
    Ok(order) => order
    Err(message) => return Err(message)
  }
  let { material, product, } = order.recipe
  let output = product.target.name()
  match player.craft(material, product, order.batches) {
    SurvivalOnly => Err("Crafting requires survival mode")
    MustRespawn => Err("Respawn before crafting")
    MissingMaterial(missing) =>
      Err("Missing \{missing} x \{material.target.name()}")
    NotEnoughSpace(amount) =>
      Err("Not enough inventory space for \{amount} x \{output}")
    Crafted(amount) => Ok("Crafted \{amount} x \{output}")
  }
}
