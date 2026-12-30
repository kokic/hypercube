///|
pub const FISHING_ROD : @schema.UniqueID = "fishing_rod"

///|
pub const SALMON : @schema.UniqueID = "salmon"

///|
pub const COOKED_SALMON : @schema.UniqueID = "cooked_salmon"

///|
pub const CAST_ROD_TEXTURE : String = "item/fishing_rod_cast"

///|
pub fn UseTarget::is_fishing_rod(self : UseTarget) -> Bool {
  self is KnownItem({ name: FISHING_ROD, .. })
}

///|
pub fn caught_fish() -> Item {
  items_by_name[SALMON]
}
