///|
priv struct WildlifeView {
  terrain : @chunk.ChunkRuntime
  player : @entity.EntityPosition
  center : @level.BlockAddress
}

///|
fn WildlifeView::new(
  terrain : @chunk.ChunkRuntime,
  player : @player.PlayerRuntime,
) -> WildlifeView {
  let pos = player.position()
  {
    terrain,
    player: @entity.EntityPosition::new(pos[0], pos[1], pos[2]),
    center: @level.BlockAddress::new(
      terrain.chunk_size, pos[0].floor().to_int(), 0, pos[2].floor().to_int(),
    ),
  }
}

///|
fn WildlifeView::nearby(
  self : WildlifeView,
  pos : @entity.EntityPosition,
) -> Bool {
  guard self.distance_squared(pos) <= 32.0 * 32.0 else { return false }
  let current = @level.BlockAddress::new(
    self.terrain.chunk_size, pos.x.floor().to_int(), 0, pos.z.floor().to_int(),
  )
  let radius = self.terrain.render_distance()
  (current.cx - self.center.cx).abs() <= radius &&
  (current.cz - self.center.cz).abs() <= radius
}

///|
fn wildlife_mix(seed : UInt32) -> UInt32 {
  let a = (seed ^ (seed >> 16)) * 0x7feb352dU
  let b = (a ^ (a >> 15)) * 0x846ca68bU
  b ^ (b >> 16)
}

///|
let wildlife_directions : FixedArray[(Int32, Int32)] = [
  (1, 0), (-1, 0), (0, 1), (0, -1),
]

///|
fn WildlifeView::distance_squared(
  self : WildlifeView,
  pos : @entity.EntityPosition,
) -> Double {
  let dx = pos.x - self.player.x
  let dy = pos.y - self.player.y
  let dz = pos.z - self.player.z
  dx * dx + dy * dy + dz * dz
}

///|
priv struct WildlifeBody {
  half_width : Double
  height : Double
}

///|
fn WildlifeView::clear_leg(
  self : WildlifeView,
  body : WildlifeBody,
  start : @entity.EntityPosition,
  end : @entity.EntityPosition,
) -> Bool {
  let min_x = start.x.min(end.x) - body.half_width
  let max_x = start.x.max(end.x) + body.half_width
  let min_y = start.y.min(end.y)
  let max_y = start.y.max(end.y) + body.height
  let min_z = start.z.min(end.z) - body.half_width
  let max_z = start.z.max(end.z) + body.half_width
  let terrain = self.terrain
  for x in min_x.floor().to_int()..<max_x.ceil().to_int() {
    for y in min_y.floor().to_int()..<max_y.ceil().to_int() {
      for z in min_z.floor().to_int()..<max_z.ceil().to_int() {
        guard @level.get_block_id(terrain.chunk_map, terrain.chunk_size, x, y, z)
          is Some(id) else { return false }
        if id == @schema.AIR_ID { continue }
        guard @block.lookup_by_internal_id(id) is Some(block) &&
          !(block.shape is Liquid) else { return false }
        let bounds = @level.bounds_at(block, terrain.chunk_map, terrain.chunk_size, x, y, z)
        for box in bounds.collision_boxes() {
          if x.to_double() + box.min[0].to_double() < max_x &&
            x.to_double() + box.max[0].to_double() > min_x &&
            y.to_double() + box.min[1].to_double() < max_y &&
            y.to_double() + box.max[1].to_double() > min_y &&
            z.to_double() + box.min[2].to_double() < max_z &&
            z.to_double() + box.max[2].to_double() > min_z {
            return false
          }
        }
      }
    }
  }
  true
}

///|
// Sweep only the remaining axis-aligned legs, not the whole original step:
// closing a gate behind an animal must not block its escape.
fn WildlifeView::clear_step(
  self : WildlifeView,
  body : WildlifeBody,
  from : @entity.EntityPosition,
  target : @entity.EntityPosition,
) -> Bool {
  if from.y == target.y {
    return self.clear_leg(body, from, target)
  }
  let corner = from.step_corner(target)
  self.clear_leg(body, from, corner) && self.clear_leg(body, corner, target)
}

///|
fn MobRuntime::spawn_wild(
  self : MobRuntime,
  id : String,
  kind : @entity.MobKind,
  node : PathNode,
  yaw : Double,
) -> Bool {
  let pos = node.position()
  self.spawn(
    MobSpawnRequest::new(
      id, kind, pos.x, pos.y, pos.z, yaw~, mob_spec(kind).scale,
    ),
  )
}

///|
fn MobRuntime::retire_wild(self : MobRuntime, id : String) -> Unit {
  self.animation_requests.remove(id)
  self.entity_runtime.despawn(id)
  self.pending_spawns.remove(id)
  self.pending_despawns.insert(id)
}
