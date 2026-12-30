///|
pub struct CraftMaterialView {
  name : String
  available : Int32
  required : Int32
  missing : Bool
}

///|
pub struct CraftRecipeView {
  product : InventorySlotView
  materials : FixedArray[CraftMaterialView]
  status : String
}

///|
fn craft_recipe_view(preview : @player.CraftPreview) -> CraftRecipeView? {
  let status = match preview.blocked {
    None => "ready"
    Some(MissingMaterial(_, _)) => "missing"
    Some(NotEnoughSpace(_)) => "full"
    Some(MustRespawn) => "dead"
    Some(SurvivalOnly) => return None
  }
  Some({
    product: inventory_slot_view(preview.product),
    materials: preview.materials.map(entry => {
      let required = entry.material.count()
      {
        name: entry.material.name(),
        available: entry.available,
        required,
        missing: entry.available < required,
      }
    }),
    status,
  })
}
