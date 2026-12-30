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
  if face is @shape.FaceName::PosY {
    UseOnAction::ReplaceBlock(
      pos~,
      expected=AnyOf([
        "grass", "pre-classic.grass", "grass_snow", "classic.grass_snow",
      ]),
      block="grass_path",
      held_item=None,
      require_above_air=true,
    )
  } else {
    UseOnAction::None
  }
}
