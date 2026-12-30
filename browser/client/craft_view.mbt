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
  max_output : Int32?
}

///|
fn craft_recipe_view(preview : @player.CraftPreview) -> CraftRecipeView? {
  let status = match preview.availability {
    Ready(_) => "ready"
    MaximumOnly(_) => "max_only"
    Blocked(MissingMaterial(_, _)) => "missing"
    Blocked(NotEnoughSpace(_)) => "full"
    Blocked(MustRespawn) => "dead"
    Blocked(SurvivalOnly) => return None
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
    max_output: match preview.availability {
      Ready(amount) | MaximumOnly(amount) => Some(amount)
      Blocked(_) => None
    },
  })
}
