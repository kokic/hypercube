///|
fn GameRuntime::spawn_drop(
  self : GameRuntime,
  stack : @player.InventoryStack,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Unit {
  self.dropped_items.push(@player.DroppedItem::spawn(stack, wx, wy, wz))
}
