///|
pub struct HarvestItem {
  name : @schema.UniqueID
  category : @item.Category
  count : Int32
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
  mining : MiningTime
  drops : ReadOnlyArray[HarvestItem]
}

///|
fn harvestable(id : @schema.InternalID) -> Harvestable? {
  guard lookup_by_internal_id(id) is Some(placed) && placed.is_selectable() &&
    placed.name != "bedrock" else { None }
  // State zero defines mining time and the default drop for all orientations.
  guard lookup_by_internal_id(placed.internal_id(state=0)) is Some(base) else {
    return None
  }
  let drops : ReadOnlyArray[HarvestItem] = match placed.shape {
    Plant(WheatShoot | WheatSprout | WheatHead) =>
      [{ name: @item.WHEAT_SEEDS, category: @item.Item, count: 1 }]
    Plant(RipeWheat) => [
      { name: @item.WHEAT_SEEDS, category: @item.Item, count: 2 },
      { name: @item.WHEAT, category: @item.Item, count: 1 },
    ]
    _ if placed.name == "farmland" =>
      [{ name: "dirt", category: @item.Block, count: 1 }]
    _ if placed.name == "fruiting_oak_leaves" =>
      [{ name: "apple", category: @item.Item, count: 1 }]
    _ => {
      guard base.category == @item.Block else { return None }
      let count = match placed.shape {
        Slab if placed.state == @genus.SLAB_DOUBLE_STATE => 2
        VerticalSlab if placed.state == @genus.VERTICAL_SLAB_DOUBLE_STATE => 2
        _ => 1
      }
      [{ name: base.name, category: base.category, count, }]
    }
  }
  Some({ mining: base.mining, drops, })
}

///|
pub(all) enum ImpactMaterial {
  Soft
  Timber
  Hard
}

///|
priv enum MiningTime {
  Fixed(Double, ImpactMaterial)
  Loose
  Wood
  Rock(Double)
}

///|
pub fn Block::impact_material(self : Block) -> ImpactMaterial {
  match self.mining {
    Loose => Soft
    Wood => Timber
    Rock(_) => Hard
    Fixed(_, material) => material
  }
}

///|
fn mining_time(
  name : @schema.UniqueID,
  shape : Shape,
  material : Material,
) -> MiningTime {
  match name {
    "dirt" | "grass" | "pre-classic.grass" | "grass_snow" | "classic.grass_snow" |
    "grass_path" | "farmland" | "sand" | "classic.gravel" | "classic.snow" |
    "clay" => Loose
    _ if material is TintedLeaf => Fixed(0.24, Soft)
    "glass" | "glass_pane" => Fixed(0.24, Hard)
    _ if name.has_suffix("_wool") => Fixed(1.2, Soft)
    _ if is_log(name) || is_planks(name) || name == ContainerKind::Barrel.name() =>
      Wood
    "obsidian" | "classic.obsidian" | "crying_obsidian" | "glowing_obsidian" =>
      Rock(2.4)
    "classic.coal_ore" | "classic.iron_ore" | "classic.gold_ore" |
    "classic.diamond_ore" | "classic.lapis_ore" | "classic.redstone_ore" |
    "classic.emerald_ore" | "stone" | "deepslate" | "cobblestone" |
    "pre-classic.cobblestone" | "furnace" | "bricks" | "netherrack" | "sandstone" |
    "sandstone_smooth" | "sandstone_carved" => Rock(1.2)
    _ =>
      match shape {
        Plant(_) => Fixed(0.16, Soft)
        Torch | RedstoneTorch | RedstoneTorchClassic => Fixed(0.16, Timber)
        Cactus => Fixed(0.4, Soft)
        Door(_) | Fence | FenceGate(_) | Trapdoor(_) | CampCot | Ladder(_) |
        Stairs(_) | Waymark(_) => Wood
        _ => Fixed(1.2, Hard)
      }
  }
}

///|
pub fn mining_seconds(
  id : @schema.InternalID,
  held : @item.UseTarget?,
) -> Double? {
  guard harvestable(id) is Some({ mining, .. }) else { None }
  let tool = match held {
    Some(KnownItem(item)) => item.profile.mining_tool
    Some(KnownBlock(_)) | None => None
  }
  match mining {
    Fixed(seconds, _) => Some(seconds)
    Loose => Some(if tool is Some(Shovel) { 0.16 } else { 0.56 })
    Wood => Some(if tool is Some(Axe) { 0.4 } else { 1.2 })
    Rock(seconds) => Some(if tool is Some(Pickaxe) { seconds / 3.0 } else { seconds })
  }
}

///|
pub fn harvest(id : @schema.InternalID) -> ReadOnlyArray[HarvestItem]? {
  harvestable(id).map(block => block.drops)
}
