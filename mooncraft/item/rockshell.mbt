///|
pub const ROCKSHELL_PLATE : @schema.UniqueID = "rockshell_plate"

///|
pub const ROCKSHELL_SHIELD : @schema.UniqueID = "rockshell_shield"

///|
pub fn UseTarget::is_shield(self : UseTarget) -> Bool {
  self is KnownItem({ name: ROCKSHELL_SHIELD, .. })
}
