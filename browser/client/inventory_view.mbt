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
  label : String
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
  belt_lantern : InventorySlotView?
  can_move_belt_lantern : Bool
  inventory_open : Bool
  container : ContainerView?
  field_map : FieldMapView?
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
fn GameRuntime::slot_views(
  self : GameRuntime,
  slots : ArrayView[@player.InventoryStack?],
) -> FixedArray[InventorySlotView?] {
  FixedArray::makei(slots.length(), i => {
    guard slots[i] is Some(stack) else { None }
    let view = inventory_slot_view(stack)
    if stack.target.is_camp_compass() {
      Some({ ..view, texture: { name: self.compass_texture() }, })
    } else {
      Some(view)
    }
  })
}

///|
fn smelting_label(recipe : @player.SmeltingRecipe) -> String {
  let input = @i18n.item_display_name(recipe.material.target.name())
  let output = @i18n.item_display_name(recipe.product.target.name())
  let count = recipe.product.count
  let amount = if count == 1 { "" } else { " ×\{count}" }
  "\{input} → \{output}\{amount}"
}

///|
let smelting_menu : String = @player.smelting_recipes
  .iter()
  .map(smelting_label)
  .join(" · ")

///|
let fuel_menu : String = @player.furnace_fuels
  .iter()
  .map(rule => {
    let name = @i18n.item_display_name(rule.material.name())
    let seconds = rule.ticks / @level.TICKS_PER_SECOND
    "\{name} \{seconds}s"
  })
  .join(" / ")

///|
fn furnace_label(status : @player.SmeltingStatus) -> String {
  match status {
    Idle => "\{smelting_menu} · Fuel: \{fuel_menu}"
    OutputBlocked(recipe) => "\{smelting_label(recipe)} · Take output first"
    NeedsFuel(recipe) => "\{smelting_label(recipe)} · Add fuel: \{fuel_menu}"
    Smelting(recipe) => "\{smelting_label(recipe)} · Smelting"
  }
}

///|
fn GameRuntime::container_view(
  self : GameRuntime,
  contents : @player.ContainerInventory,
) -> ContainerView {
  let title = @i18n.item_display_name(contents.kind().name())
  match contents {
    Barrel(barrel) => { title, slots: self.slot_views(barrel.slots()), furnace: None, }
    Furnace(furnace) => {
      title,
      slots: self.slot_views(furnace.slots()),
      furnace: Some({
        label: furnace_label(furnace.status()),
        progress: furnace.progress(),
        burn_seconds: furnace.burn_seconds(),
      }),
    }
  }
}

///|
fn GameRuntime::inventory_view(
  self : GameRuntime,
  contents~ : @player.ContainerInventory? = match self.inventory_panel {
    Container(pos) => self.chunk_runtime.container_inventory(pos)
    _ => None
  },
) -> InventoryView {
  let snapshot = self.player_runtime.inventory_snapshot()
  {
    game_mode: snapshot.game_mode,
    selected_hotbar_index: snapshot.selected_hotbar_index.value,
    inventory_slots: self.slot_views(snapshot.slots()),
    belt_lantern: snapshot.belt_lantern.map(lamp => inventory_slot_view(lamp.stack)),
    can_move_belt_lantern: self.in_backpack() && snapshot.can_move_belt_lantern(),
    inventory_open: snapshot.inventory_open,
    container: contents.map(container => self.container_view(container)),
    field_map: match self.inventory_panel {
      FieldMap(sheet) => Some(sheet)
      _ => None
    },
  }
}
