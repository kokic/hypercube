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
        let source = material.name()
        let output = product.target.name()
        "\{material.count()} \{source} -> \{product.count} \{output}"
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
  match player.craft(material, product, batches=order.batches) {
    Err(SurvivalOnly) => Err("Crafting requires survival mode")
    Err(MustRespawn) => Err("Respawn before crafting")
    Err(MissingMaterial(missing)) =>
      Err("Missing \{missing} x \{material.name()}")
    Err(NotEnoughSpace(amount)) =>
      Err("Not enough inventory space for \{amount} x \{output}")
    Ok(amount) => Ok("Crafted \{amount} x \{output}")
  }
}
