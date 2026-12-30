///|
pub struct Food {
  nutrition : Double
  saturation : Double
}

///|
pub fn UseTarget::food(self : UseTarget) -> Food? {
  match self {
    KnownItem(item) => item.profile.food
    KnownBlock(_) => None
  }
}

///|
fn shovel_use_on(pos : @schema.BlockPos, face : @shape.FaceName) -> UseOnAction {
  guard face is @shape.FaceName::PosY else { None }
  fn replace(expected : BlockSelector, block : @schema.UniqueID) -> UseOnAction {
    ReplaceBlock(pos~, expected~, block~, held_item=None, require_above_air=true)
  }
  Batch([
    replace(Exact("dirt"), "farmland"),
    replace(
      AnyOf(["grass", "pre-classic.grass", "grass_snow", "classic.grass_snow"]),
      "grass_path",
    ),
  ])
}
