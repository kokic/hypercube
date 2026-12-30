///|
pub const CAMP_COMPASS : @schema.UniqueID = "camp_compass"

///|
pub fn UseTarget::is_camp_compass(self : UseTarget) -> Bool {
  self is KnownItem({ name: CAMP_COMPASS, .. })
}

///|
/// Clockwise from straight ahead. In the source sprites the red tip points
/// down at 00, left at 08, up at 16 and right at 24.
pub let compass_frames : ReadOnlyArray[String] = ReadOnlyArray::makei(32, i => {
  let frame = (i + 16) % 32
  if frame < 10 { "item/compass_0\{frame}" } else { "item/compass_\{frame}" }
})
