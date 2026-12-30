///|
pub(all) enum MiningTool {
  Shovel
  Pickaxe
  Axe
}

///|
pub(all) struct ItemProfile {
  food : Food?
  mining_tool : MiningTool?
  melee_damage : Int32
  use_action : (ItemStack, @schema.BlockPos) -> UseAction
  use_on_action : (@schema.BlockPos, @shape.FaceName) -> UseOnAction
  /// Whether targeting this item should let a raycast stop on liquid blocks.
  include_liquid : Bool
}

///|
pub fn melee_damage(held : UseTarget?) -> Int32 {
  match held {
    Some(KnownItem(item)) => item.profile.melee_damage
    Some(KnownBlock(_)) | None => generic_profile.melee_damage
  }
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
  melee_damage: 1,
  use_action: generic_use_action,
  use_on_action: (_, _) => None,
  include_liquid: false,
}

///|
fn mining_profile(tool : MiningTool) -> ItemProfile {
  { ..generic_profile, mining_tool: Some(tool), }
}

///|
let shovel_profile : ItemProfile = {
  ..mining_profile(Shovel),
  use_on_action: shovel_use_on,
}
