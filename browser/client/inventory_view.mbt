///|
/// Build inventory UI views from the canonical block and item registries.
fn collect_inventory_items() -> Array[@ui.UiItemView] {
  [
    ..@block.blocks
    .filter(block => block.category != @item.None)
    .map(@ui.block_to_ui_item),

    //
    ..@item.items
    .filter(item => item.category != @item.None)
    .map(@ui.item_to_ui_item),
  ]
}

///|
/// Browser-ready inventory data, derived from the canonical item registry.
pub struct InventoryView {
  game_mode : String
  selected_hotbar_index : Int32
  hotbar_slots : FixedArray[@ui.UiItemView?]
  inventory_open : Bool
}

///|
let inventory_items : FixedArray[@ui.UiItemView] = FixedArray::from_array(
  collect_inventory_items(),
)

///|
let ui_items_by_key : Map[(String, String), @ui.UiItemView] = {
  let items : Map[(String, String), @ui.UiItemView] = Map([])
  for item in inventory_items {
    let key = (item.name, item.category)
    if !items.contains(key) {
      items[key] = item
    }
    let fallback = (item.name, "none")
    if !items.contains(fallback) {
      items[fallback] = item
    }
  }
  items
}

///|
fn resolve_ui_item(name : String, category : String) -> @ui.UiItemView? {
  guard !name.is_empty() else { None }
  for category in [category, "block", "item", "none"] {
    if ui_items_by_key.get((name, category)) is Some(item) {
      return Some(item)
    }
  }
  None
}

///|
fn resolve_hotbar_slot(slot : @player.HotbarSlot?) -> @player.HotbarSlot? {
  slot
  .bind(slot => resolve_ui_item(slot.name, slot.category))
  .map(item => @player.HotbarSlot::new(item.name, item.category))
}

///|
fn GameRuntime::inventory_view(self : GameRuntime) -> InventoryView {
  let snapshot = self.player_runtime.inventory_snapshot()
  {
    game_mode: snapshot.game_mode,
    selected_hotbar_index: snapshot.selected_hotbar_index,
    hotbar_slots: FixedArray::makei(snapshot.hotbar_slots.length(), i => {
      snapshot.hotbar_slots[i].bind(slot => resolve_ui_item(slot.name, slot.category))
    }),
    inventory_open: snapshot.inventory_open,
  }
}
