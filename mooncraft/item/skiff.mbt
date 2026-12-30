///|
pub const SKIFF : @schema.UniqueID = "skiff"

///|
pub fn UseTarget::is_skiff(self : UseTarget) -> Bool {
  self is KnownItem({ name: SKIFF, .. })
}
