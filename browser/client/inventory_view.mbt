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
/// Keep the icon payload flat for the shared item renderer. Counts belong to
/// individual slots, never to the shared catalog entry.
pub struct HotbarSlotView {
  name : @schema.UniqueID
  kind : String
  shape : String
  material : String
  category : String
  top : @ui.UiTexture
  side : @ui.UiTexture
  bottom : @ui.UiTexture
  texture : @ui.UiTexture
  count : Int32
}

///|
pub struct InventoryView {
  game_mode : String
  selected_hotbar_index : Int32
  hotbar_slots : FixedArray[HotbarSlotView?]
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
  }
  items
}

///|
fn hotbar_slot_view(slot : @player.HotbarSlot) -> HotbarSlotView? {
  ui_items_by_key.get((slot.name, slot.category)).map(item => HotbarSlotView::{
    name: item.name,
    kind: item.kind,
    shape: item.shape,
    material: item.material,
    category: item.category,
    top: item.top,
    side: item.side,
    bottom: item.bottom,
    texture: item.texture,
    count: slot.count,
  })
}

///|
fn GameRuntime::inventory_view(self : GameRuntime) -> InventoryView {
  let snapshot = self.player_runtime.inventory_snapshot()
  {
    game_mode: snapshot.game_mode,
    selected_hotbar_index: snapshot.selected_hotbar_index,
    hotbar_slots: FixedArray::makei(snapshot.hotbar_slots.length(), i => {
      snapshot.hotbar_slots[i].bind(hotbar_slot_view)
    }),
    inventory_open: snapshot.inventory_open,
  }
}
