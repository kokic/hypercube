///|
pub struct HarvestItem {
  name : @schema.UniqueID
  category : @item.Category
}

///|
pub struct BerryPick {
  shoot : @schema.InternalID
  berries : @item.Item
}

///|
pub fn pick_berries(id : @schema.InternalID) -> BerryPick? {
  guard lookup_by_internal_id(id) is Some(block) &&
    block.shape is Plant(RipeBerryBush) else { None }
  Some({
    shoot: block.internal_id(state=0),
    berries: @item.lookup_by_name("sweet_berries").unwrap(),
  })
}

///|
priv struct Harvestable {
  placed : Block
  base : Block
}

///|
fn harvestable(id : @schema.InternalID) -> Harvestable? {
  guard lookup_by_internal_id(id) is Some(placed) && placed.is_selectable() &&
    placed.name != "bedrock" else { None }
  // State zero defines mining time and the default drop for all orientations.
  guard lookup_by_internal_id(placed.internal_id(state=0)) is Some(base) &&
    base.category == @item.Block else { None }
  Some({ placed, base, })
}

///|
priv enum MiningTime {
  Fixed(Double)
  Loose
  Wood
  Rock(Double)
}

///|
fn mining_time(name : @schema.UniqueID, shape : Shape) -> MiningTime {
  match name {
    "dirt" | "grass" | "pre-classic.grass" | "grass_snow" | "classic.grass_snow" |
    "grass_path" | "sand" | "classic.gravel" | "classic.snow" | "clay" => Loose
    "oak_leaves" | "classic.oak_leaves" | "glass" => Fixed(0.24)
    "oak_planks" => Wood
    _ if is_log(name) || name == ContainerKind::Barrel.name() => Wood
    "obsidian" | "classic.obsidian" | "crying_obsidian" | "glowing_obsidian" =>
      Rock(2.4)
    "classic.coal_ore" | "classic.iron_ore" | "classic.gold_ore" |
    "classic.diamond_ore" | "classic.lapis_ore" | "classic.redstone_ore" |
    "classic.emerald_ore" | "stone" | "deepslate" | "cobblestone" |
    "pre-classic.cobblestone" | "furnace" | "bricks" | "netherrack" | "sandstone" |
    "sandstone_smooth" | "sandstone_carved" => Rock(1.2)
    _ =>
      match shape {
        Plant(_) | Torch | RedstoneTorch | RedstoneTorchClassic => Fixed(0.16)
        Cactus => Fixed(0.4)
        Door(_) | FenceGate(_) | CampCot | Ladder(_) | Stairs => Wood
        _ => Fixed(1.2)
      }
  }
}

///|
pub fn mining_seconds(
  id : @schema.InternalID,
  held : @item.UseTarget?,
) -> Double? {
  guard harvestable(id) is Some({ base, .. }) else { None }
  let tool = match held {
    Some(KnownItem(item)) => item.profile.mining_tool
    Some(KnownBlock(_)) | None => None
  }
  match base.mining {
    Fixed(seconds) => Some(seconds)
    Loose => Some(if tool is Some(Shovel) { 0.16 } else { 0.56 })
    Wood => Some(if tool is Some(Axe) { 0.4 } else { 1.2 })
    Rock(seconds) => Some(if tool is Some(Pickaxe) { seconds / 3.0 } else { seconds })
  }
}

///|
pub fn harvest(id : @schema.InternalID) -> (HarvestItem, Int32)? {
  guard harvestable(id) is Some({ placed: block, base: item }) else { None }
  if block.name == "fruiting_oak_leaves" {
    let apple = @item.lookup_by_name("apple").unwrap()
    return Some(({ name: apple.name, category: apple.category }, 1))
  }
  let count = match block.shape {
    Slab if block.state == @genus.SLAB_DOUBLE_STATE => 2
    VerticalSlab if block.state == @genus.VERTICAL_SLAB_DOUBLE_STATE => 2
    _ => 1
  }
  Some(({ name: item.name, category: item.category }, count))
}
