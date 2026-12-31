///|
priv struct FishingSpot {
  block : @schema.BlockPos
  x : Double
  y : Double
  z : Double
}

///|
fn GameRuntime::fishing_surface(
  self : GameRuntime,
  hit : @level.RaycastResult,
) -> Bool {
  guard hit.face is PosY &&
    hit.distance > 0.0 &&
    @block.lookup_by_internal_id(hit.internal_id) is Some(block) &&
    block.is_water() else {
    return false
  }
  // The liquid box stops short of the cell ceiling even under another block.
  let pos = hit.block
  @level.get_block_id(
    self.chunk_runtime.chunk_map(),
    self.chunk_runtime.chunk_size,
    pos.x,
    pos.y + 1,
    pos.z,
  ) == Some(@schema.AIR_ID)
}

///|
fn GameRuntime::fishing_target(
  self : GameRuntime,
  hit : @level.RaycastResult,
) -> FishingSpot? {
  guard self.fishing_surface(hit) else { return None }
  let (x, y, z) = hit.click
  let surface = hit.block.y.to_double() + y.to_double()
  guard self.player_eye()[1] > surface else { return None }
  Some({
    block: hit.block,
    x: hit.block.x.to_double() + x.to_double(),
    y: surface,
    z: hit.block.z.to_double() + z.to_double(),
  })
}

///|
fn GameRuntime::can_fish(self : GameRuntime, spot : FishingSpot) -> Bool {
  let eye = self.player_eye()
  // The line stays attached to the original point, independent of the view.
  let line : FixedArray[Double] = [
    spot.x - eye[0],
    spot.y - eye[1],
    spot.z - eye[2],
  ]
  line[1] < 0.0 && self.can_target(eye, spot.block) &&
  @level.raycast_blocks(
    self.chunk_runtime.chunk_map(),
    self.chunk_runtime.chunk_size,
    eye,
    line,
    INTERACTION_DISTANCE,
    @schema.AIR_ID,
    true,
    clip_to_loaded=self.world,
  ) is Hit(hit) && hit.block == spot.block && self.fishing_surface(hit)
}
