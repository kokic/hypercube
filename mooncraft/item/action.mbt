///|
pub enum BlockSelector {
  Exact(@schema.UniqueID)
  AnyOf(Array[@schema.UniqueID])
}

///|
pub fn BlockSelector::matches(
  selector : BlockSelector,
  name : @schema.UniqueID,
) -> Bool {
  match selector {
    Exact(expected) => name == expected
    AnyOf(names) => {
      for expected in names {
        guard name != expected else { return true }
      }
      false
    }
  }
}

///|
pub enum UseOnAction {
  None
  EmptyHand(@schema.BlockPos, @shape.FaceName)
  Sow(@schema.BlockPos)
  ReplaceBlock(
    pos~ : @schema.BlockPos,
    expected~ : BlockSelector,
    block~ : @schema.UniqueID,
    held_item~ : @schema.UniqueID?,
    require_above_air~ : Bool,
  )
  PlaceBlock(
    target~ : @schema.BlockPos,
    face~ : @shape.FaceName,
    name~ : @schema.UniqueID,
    click~ : (Float, Float, Float),
  )
  Batch(Array[UseOnAction])
}

///|
pub enum UseAction {
  BreakBlock(@schema.BlockPos)
  Batch(Array[UseAction])
}
