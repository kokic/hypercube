///|
/// A two-cell door contributes one drop, at the half that was broken.
pub struct BrokenBlock {
  pos : @schema.BlockPos
  id : @schema.InternalID
}

///|
/// Resolve every dependent cell before removing the support. A missing chunk
/// or mismatched door must neither split the structure nor produce drops.
pub fn ChunkRuntime::break_block(
  self : ChunkRuntime,
  pos : @schema.BlockPos,
  id : @schema.InternalID,
) -> Array[BrokenBlock] {
  fn at(pos : @schema.BlockPos) -> @schema.InternalID? {
    @level.get_block_id(self.chunk_map, self.chunk_size, pos.x, pos.y, pos.z)
  }
  guard @block.lookup_by_internal_id(id) is Some(block) && block.is_selectable() else {
    return []
  }
  let broken : Array[BrokenBlock] = [{ pos, id, }]
  self.each_attachment(pos, (neighbor, fixture, _) => {
    let { x, y, z } = neighbor
    let address = @level.BlockAddress::new(self.chunk_size, x, y, z)
    ignore(self.ensure_column(address.cx, address.cz))
    broken.push({ pos: neighbor, id: fixture.internal_id() })
  })
  // Wheat on farmland is already included by each_attachment. Only loose
  // plants on grass or dirt need the separate lookup above their support.
  if @block.is_plant_soil(id) {
    let above = @geometry.FaceName::PosY.neighbor(pos)
    if at(above) is Some(plant) &&
      @block.lookup_by_internal_id(plant) is Some({ shape: Plant(_), .. }) {
      broken.push({ pos: above, id: plant })
    }
  }
  let writes : Array[BlockWrite] = []
  for cell in broken {
    let { x, y, z } = cell.pos
    guard at(cell.pos) == Some(cell.id) else { return [] }
    writes.push({ x, y, z, id: @schema.AIR_ID })
    if @block.door_pair(cell.id) is Some(door) {
      let other = @schema.BlockPos(x, door.other_y(y), z)
      guard at(other).bind(@block.door_pair) is Some(pair) && door.matches(pair) else {
        return []
      }
      writes.push({ x, y: other.y, z, id: @schema.AIR_ID })
    }
  }
  guard self.commit_block_writes(writes, None) is Ok(_) else { return [] }
  broken
}
