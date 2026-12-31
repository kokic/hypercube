///|
pub const SHORTBOW : @schema.UniqueID = "shortbow"

///|
pub const ARROW : @schema.UniqueID = "arrow"

///|
pub fn UseTarget::is_shortbow(self : UseTarget) -> Bool {
  self is KnownItem({ name: SHORTBOW, .. })
}
