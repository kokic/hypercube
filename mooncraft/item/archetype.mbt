///|
pub struct Food {
  nutrition : Double
  saturation : Double
}

///|
pub fn item_food(name : String, category : String) -> Food? {
  match UseTarget::from_wire(name, category) {
    KnownItem(item) => item.profile.food
    _ => None
  }
}

///|
pub fn shovel_use_on(
  _stack : ItemStack,
  x : Int32,
  y : Int32,
  z : Int32,
  face : @shape.FaceName,
  _click : (Float, Float, Float),
) -> UseOnAction {
  if face is @shape.FaceName::PosY {
    UseOnAction::ReplaceBlock(
      wx=x,
      wy=y,
      wz=z,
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
