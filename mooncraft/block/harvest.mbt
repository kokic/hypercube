///|
pub struct HarvestItem {
  name : @schema.UniqueID
  category : @item.Category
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
pub fn mining_seconds(
  id : @schema.InternalID,
  held : @item.UseTarget?,
) -> Double? {
  guard harvestable(id) is Some({ base, .. }) else { None }
  match base.name {
    "dirt" | "grass" | "pre-classic.grass" | "grass_snow" | "classic.grass_snow" |
    "grass_path" | "sand" | "classic.gravel" | "classic.snow" | "clay" =>
      match held {
        Some(KnownItem(item)) if item.profile.digs_loose_blocks => Some(0.16)
        _ => Some(0.56)
      }
    "oak_leaves" | "classic.oak_leaves" | "glass" => Some(0.24)
    "obsidian" | "classic.obsidian" | "crying_obsidian" | "glowing_obsidian" =>
      Some(2.4)
    _ =>
      match base.shape {
        Plant(_) | Torch | RedstoneTorch | RedstoneTorchClassic => Some(0.16)
        Cactus => Some(0.4)
        _ => Some(1.2)
      }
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
