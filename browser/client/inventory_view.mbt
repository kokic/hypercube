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
pub struct InventorySlotView {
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
pub struct FurnaceView {
  progress : Double
  burn_seconds : Double
}

///|
pub struct ContainerView {
  title : String
  slots : FixedArray[InventorySlotView?]
  furnace : FurnaceView?
}

///|
pub struct InventoryView {
  game_mode : String
  selected_hotbar_index : Int32
  inventory_slots : FixedArray[InventorySlotView?]
  inventory_open : Bool
  container : ContainerView?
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
fn inventory_slot_view(slot : @player.InventoryStack) -> InventorySlotView {
  let item = ui_items_by_key[(slot.target.name(), slot.target.category().tag())]
  {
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
  }
}

///|
fn slot_views(
  slots : ArrayView[@player.InventoryStack?],
) -> FixedArray[InventorySlotView?] {
  FixedArray::makei(slots.length(), i => slots[i].map(inventory_slot_view))
}

///|
fn GameRuntime::inventory_view(self : GameRuntime) -> InventoryView {
  InventoryView::new(
    self.player_runtime.inventory_snapshot(),
    self.open_container.bind(pos => self.chunk_runtime.container_inventory(pos)),
  )
}

///|
fn ContainerView::new(contents : @player.ContainerInventory) -> ContainerView {
  let title = @i18n.item_display_name(contents.kind().name())
  match contents {
    Barrel(barrel) => { title, slots: slot_views(barrel.slots()), furnace: None, }
    Furnace(furnace) => {
      title,
      slots: slot_views(furnace.slots()),
      furnace: Some({
        progress: furnace.progress(),
        burn_seconds: furnace.burn_seconds(),
      }),
    }
  }
}

///|
fn InventoryView::new(
  snapshot : @player.PlayerInventorySnapshot,
  container : @player.ContainerInventory?,
) -> InventoryView {
  {
    game_mode: snapshot.game_mode,
    selected_hotbar_index: snapshot.selected_hotbar_index.value,
    inventory_slots: slot_views(snapshot.slots()),
    inventory_open: snapshot.inventory_open,
    container: container.map(ContainerView::new),
  }
}
