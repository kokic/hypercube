///|
fn bucket_use_on(
  _stack : ItemStack,
  x : Int32,
  y : Int32,
  z : Int32,
  _face : @shape.FaceName,
  _click : (Float, Float, Float),
) -> UseOnAction {
  Batch([
    ReplaceBlock(
      wx=x,
      wy=y,
      wz=z,
      expected=BlockSelector::Exact("water"),
      neo=BlockSelector::Exact(@schema.AIR_NAME),
      require_above_air=false,
    ),
  ])
}
