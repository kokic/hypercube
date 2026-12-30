///|
pub(all) enum MiningTool {
  Shovel
  Pickaxe
}

///|
pub(all) struct ItemProfile {
  food : Food?
  mining_tool : MiningTool?
  use_action : (ItemStack, Array[Int32]) -> UseAction
  use_on_action : (
    ItemStack,
    Int32,
    Int32,
    Int32,
    @shape.FaceName,
    (Float, Float, Float),
  ) -> UseOnAction
  /// Whether targeting this item should let a raycast stop on liquid blocks.
  include_liquid : Bool
}

///|
pub fn UseTarget::includes_liquid(self : UseTarget) -> Bool {
  match self {
    KnownItem(item) => item.profile.include_liquid
    KnownBlock(_) => false
  }
}

///|
fn generic_use_action(_stack : ItemStack, block : Array[Int32]) -> UseAction {
  UseAction::Batch([
    UseAction::BreakBlock(wx=block[0], wy=block[1], wz=block[2]),
  ])
}

///|
fn generic_use_on_action(
  _stack : ItemStack,
  _x : Int32,
  _y : Int32,
  _z : Int32,
  _face : @shape.FaceName,
  _click : (Float, Float, Float),
) -> UseOnAction {
  UseOnAction::None
}

///|
let generic_profile : ItemProfile = {
  food: None,
  mining_tool: None,
  use_action: generic_use_action,
  use_on_action: generic_use_on_action,
  include_liquid: false,
}

///|
let shovel_profile : ItemProfile = {
  ..generic_profile,
  mining_tool: Some(Shovel),
  use_on_action: shovel_use_on,
}

///|
let pickaxe_profile : ItemProfile = {
  ..generic_profile,
  mining_tool: Some(Pickaxe),
}

///|
let apple_profile : ItemProfile = {
  ..generic_profile,
  food: Some({ nutrition: 4.0, saturation: 2.4 }),
}
