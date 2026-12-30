///|
pub const FIELD_MAP : @schema.UniqueID = "field_map"

///|
pub fn UseTarget::is_field_map(self : UseTarget) -> Bool {
  self is KnownItem({ name: FIELD_MAP, .. })
}
