///|
pub(all) enum MiningTool {
  Shovel
  Pickaxe
}

///|
pub(all) struct ItemProfile {
  food : Food?
  mining_tool : MiningTool?
  use_action : (ItemStack, @schema.BlockPos) -> UseAction
  use_on_action : (@schema.BlockPos, @shape.FaceName) -> UseOnAction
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
fn generic_use_action(
  _stack : ItemStack,
  block : @schema.BlockPos,
) -> UseAction {
  UseAction::Batch([BreakBlock(block)])
}

///|
let generic_profile : ItemProfile = {
  food: None,
  mining_tool: None,
  use_action: generic_use_action,
  use_on_action: (_, _) => None,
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
