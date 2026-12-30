///|
pub const WHEAT_SEEDS : @schema.UniqueID = "wheat_seeds"

///|
pub const WHEAT : @schema.UniqueID = "wheat"

///|
pub const BREAD : @schema.UniqueID = "bread"

///|
let wheat_seeds_profile : ItemProfile = {
  ..generic_profile,
  use_on_action: (pos, face) => {
    if face is @shape.FaceName::PosY {
      Sow(pos)
    } else {
      None
    }
  },
}
