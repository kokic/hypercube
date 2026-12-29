///|
fn craft_transaction(
  inventory : @player.PlayerInventoryRuntime,
  order : CraftOrder,
) -> Result[String, String] {
  let snapshot = inventory.snapshot()
  let slots = snapshot.hotbar_slots.copy()
  let material = order.recipe.material
  let required = material.count * order.batches
  let missing = take_craft_material(slots, material, required)
  guard missing == 0 else {
    return Err("Missing \{missing} x \{material.name}")
  }
  let staged = @player.PlayerInventoryRuntime::new(
    game_mode=snapshot.game_mode,
    slots~,
  )
  ignore(staged.select_hotbar(snapshot.selected_hotbar_index))
  ignore(staged.set_inventory_open(snapshot.inventory_open))
  let product = order.recipe.product
  let amount = product.count * order.batches
  guard staged.insert_stack(product, amount) == 0 else {
    return Err("Not enough hotbar space for \{amount} x \{product.name}")
  }
  ignore(inventory.restore(staged.snapshot()))
  Ok("Crafted \{amount} x \{product.name}")
}
