///|
pub type ItemId = UInt32

///|
let item_id_table : @schema.InternalIDCounter = @schema.InternalIDCounter::new()

///|
fn alloc_item_id() -> @schema.InternalID {
  item_id_table.allocate()
}

///|
pub(all) enum Grip {
  Upright
  DiagonalTool
}

///|
pub struct Item {
  name : @schema.UniqueID
  id : ItemId
  texture : String
  grip : Grip
  category : Category
  stackable : Bool
  profile : ItemProfile
}

///|
pub struct ItemStack {
  item_id : ItemId
  count : Int32
}

///|
pub fn ItemStack::from_item(item : Item, count~ : Int32 = 1) -> ItemStack {
  ItemStack::{ item_id: item.id, count, }
}

///|
pub fn Item::use_on(
  item : Item,
  stack : ItemStack,
  x : Int32,
  y : Int32,
  z : Int32,
  face : @shape.FaceName,
  click : (Float, Float, Float),
) -> UseOnAction {
  (item.profile.use_on_action)(stack, x, y, z, face, click)
}

///|
pub fn Item::use_action(
  item : Item,
  stack : ItemStack,
  block : Array[Int32],
) -> UseAction {
  (item.profile.use_action)(stack, block)
}

///|
fn Item::create(
  name : @schema.UniqueID,
  category~ : Category = Category::Item,
  profile~ : ItemProfile = generic_profile,
  grip~ : Grip = Upright,
  stackable~ : Bool = false,
  texture : String,
) -> Item {
  Item::{ name, id: alloc_item_id(), texture, grip, category, stackable, profile, }
}
