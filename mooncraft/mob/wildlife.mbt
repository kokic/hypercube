///|
priv struct WildlifeView {
  terrain : @chunk.ChunkRuntime
  player : @entity.EntityPosition
}

///|
fn WildlifeView::new(
  terrain : @chunk.ChunkRuntime,
  player : @player.PlayerRuntime,
) -> WildlifeView {
  let pos = player.position()
  { terrain, player: @entity.EntityPosition::new(pos[0], pos[1], pos[2]), }
}

///|
fn MobRuntime::spawn_woodhen(
  self : MobRuntime,
  id : String,
  node : PathNode,
  yaw : Double,
) -> Bool {
  let pos = node.position()
  self.spawn(
    MobSpawnRequest::new(
      id, Woodhen, pos.x, pos.y, pos.z, yaw~, woodhen_spec().scale,
    ),
  )
}

///|
fn MobRuntime::retire_woodhen(self : MobRuntime, id : String) -> Unit {
  self.entity_runtime.despawn(id)
  self.pending_render.push(Despawn(id))
}
