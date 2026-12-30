///|
pub struct CraftMaterialView {
  name : String
  count : Int32
}

///|
pub struct CraftRecipeView {
  product : InventorySlotView
  material : CraftMaterialView
  available : Int32
  status : String
}

///|
fn craft_recipe_view(preview : @player.CraftPreview) -> CraftRecipeView? {
  let status = match preview.blocked {
    None => "ready"
    Some(MissingMaterial(_)) => "missing"
    Some(NotEnoughSpace(_)) => "full"
    Some(MustRespawn) => "dead"
    Some(SurvivalOnly) => return None
  }
  Some({
    product: inventory_slot_view(preview.product),
    material: {
      name: preview.material.name(),
      count: preview.material.count(),
    },
    available: preview.available,
    status,
  })
}
