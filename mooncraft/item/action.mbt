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
  ReorientBlock(wx~ : Int32, wy~ : Int32, wz~ : Int32, face~ : @shape.FaceName)
  ReplaceBlock(
    wx~ : Int32,
    wy~ : Int32,
    wz~ : Int32,
    expected~ : BlockSelector,
    block~ : @schema.UniqueID,
    held_item~ : @schema.UniqueID?,
    require_above_air~ : Bool,
  )
  PlaceBlock(
    target_wx~ : Int32,
    target_wy~ : Int32,
    target_wz~ : Int32,
    face~ : @shape.FaceName,
    name~ : @schema.UniqueID,
    require_air~ : Bool,
    click~ : (Float, Float, Float),
  )
  Batch(Array[UseOnAction])
}

///|
pub enum UseAction {
  None
  BreakBlock(wx~ : Int32, wy~ : Int32, wz~ : Int32)
  Eat(nutrition~ : Double, saturation~ : Double)
  Batch(Array[UseAction])
}
