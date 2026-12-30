///|
/// A stack in world space. Y is the bottom of its collision box, independent
/// of any motion applied to the mesh by the renderer.
#derive(Debug, ToJson, FromJson)
pub(all) struct DroppedItem {
  stack : InventoryStack
  x : Double
  y : Double
  z : Double
  velocity_y : Double
  pickup_delay : Double
}

///|
pub extend DroppedItem with Debug::{to_repr}

///|
pub extend DroppedItem with ToJson::{to_json}

///|
pub extend DroppedItem with FromJson::{from_json}

///|
const DROP_SIZE : Double = 0.25

///|
const DROP_INITIAL_VELOCITY_Y : Double = 2.4

///|
const DROP_PICKUP_DELAY : Double = 0.5

///|
pub fn DroppedItem::has_valid_motion(self : DroppedItem) -> Bool {
  self.velocity_y >= -TERMINAL_VELOCITY &&
  self.velocity_y <= DROP_INITIAL_VELOCITY_Y &&
  self.pickup_delay >= 0.0 &&
  self.pickup_delay <= DROP_PICKUP_DELAY
}

///|
pub fn DroppedItem::spawn(
  stack : InventoryStack,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> DroppedItem {
  {
    stack,
    x: wx.to_double() + 0.5,
    y: wy.to_double() + (1.0 - DROP_SIZE) * 0.5,
    z: wz.to_double() + 0.5,
    velocity_y: DROP_INITIAL_VELOCITY_Y,
    pickup_delay: DROP_PICKUP_DELAY,
  }
}

///|
fn DroppedItem::within_reach(self : DroppedItem, player : PlayerRuntime) -> Bool {
  let dx = self.x - player.position[0]
  let dz = self.z - player.position[2]
  let reach = player.entity_radius + 1.0
  let feet = player.position[1]
  dx * dx + dz * dz <= reach * reach &&
  self.y + DROP_SIZE >= feet - 0.5 &&
  self.y <= feet + player.entity_height + 0.5
}

///|
pub fn DroppedItem::tick(
  self : DroppedItem,
  player : PlayerRuntime,
  delta : Double,
) -> DroppedItem? {
  // Columns stream as a unit. Never mistake an evicted floor for empty space
  // or request distant terrain just to simulate a drop.
  let column = @level.BlockAddress::new(
    player.chunk_size,
    self.x.floor().to_int(),
    player.world_min_y,
    self.z.floor().to_int(),
  )
  guard player.chunk_map.contains(column.chunk_key()) else { return Some(self) }
  let collider = PlayerCollider::{
    chunk_map: player.chunk_map,
    size: player.chunk_size,
    entity_height: DROP_SIZE,
    entity_radius: DROP_SIZE * 0.5,
  }
  let vy = (self.velocity_y - GRAVITY * delta).max(-TERMINAL_VELOCITY)
  let (y, hit) = collider.move_axis([self.x, self.y, self.z], 1, vy * delta)
  guard y >= player.world_min_y.to_double() else { return None }
  let next : DroppedItem = {
    ..self,
    y,
    velocity_y: if hit is Some(_) { 0.0 } else { vy },
    pickup_delay: (self.pickup_delay - delta).max(0.0),
  }
  guard next.pickup_delay == 0.0 && next.within_reach(player) else {
    return Some(next)
  }
  guard player.pick_up(next.stack) is Some(stack) else { return None }
  Some({ ..next, stack, })
}
