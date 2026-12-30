///|
/// World and actor context shared by every action in an interaction batch.
struct BlockInteraction {
  world : World
  chunk_map : @hashmap.HashMap[String, Array[UInt32]]
  size : Int32
  player_pos : Array[Double]
  entity_height : Double
  entity_radius : Double
}

///|
pub fn BlockInteraction::new(
  world : World,
  chunk_map : @hashmap.HashMap[String, Array[UInt32]],
  size : Int32,
  player_pos~ : Array[Double],
  entity_height~ : Double,
  entity_radius~ : Double,
) -> BlockInteraction {
  {
    world,
    chunk_map,
    size,
    player_pos,
    entity_height,
    entity_radius,
  }
}

///|
fn BlockInteraction::block_at(
  self : BlockInteraction,
  pos : @schema.BlockPos,
) -> UInt32? {
  guard self.world.contains_y(pos.y) else { None }
  get_block_id(self.chunk_map, self.size, pos.x, pos.y, pos.z)
}

///|
pub fn BlockInteraction::fits(
  self : BlockInteraction,
  id : @schema.InternalID,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  guard @block.lookup_by_internal_id(id) is Some(_) else { false }
  !self.near_body(x, y, z) ||
  self.obstruction(Map([((x, y, z), id)]), reset=false) is None
}

///|
/// Only cells overlapping the body or one horizontal neighbor can change
/// collision inside it. Keep this footprint even for a large blueprint.
pub fn BlockInteraction::near_body(
  self : BlockInteraction,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  let p = self.player_pos
  guard p.length() >= 3 else { false }
  let reach = self.entity_radius + 1.5
  y.to_double() < p[1] + self.entity_height && y.to_double() + 1.0 > p[1] &&
  (x.to_double() + 0.5 - p[0]).abs() < reach &&
  (z.to_double() + 0.5 - p[2]).abs() < reach
}

///|
/// A new neighbor can extend an existing fence or pane into the player.
/// Resolve against the final neighborhood, not the order of the writes.
pub fn BlockInteraction::obstruction(
  self : BlockInteraction,
  writes : Map[(Int32, Int32, Int32), @schema.InternalID],
  reset~ : Bool,
) -> @block.Shape? {
  guard !writes.is_empty() && self.player_pos.length() >= 3 else { None }
  fn after(pos : @schema.BlockPos) -> @schema.InternalID {
    match writes.get((pos.x, pos.y, pos.z)) {
      Some(id) => id
      None if reset => @schema.AIR_ID
      None => self.block_at(pos).unwrap_or(@schema.AIR_ID)
    }
  }
  self.body_overlap(after, changed=pos => writes.contains((pos.x, pos.y, pos.z)))
}

///|
/// A restored body may overlap any existing block, not just a changed cell
/// or a connection affected by its neighbor.
pub fn BlockInteraction::embedded(self : BlockInteraction) -> Bool {
  self.player_pos.length() >= 3 &&
  self.body_overlap(pos => self.block_at(pos).unwrap_or(@schema.AIR_ID)) is Some(_)
}

///|
fn BlockInteraction::body_overlap(
  self : BlockInteraction,
  after : (@schema.BlockPos) -> @schema.InternalID,
  changed? : (@schema.BlockPos) -> Bool,
) -> @block.Shape? {
  let p = self.player_pos
  let r = self.entity_radius
  for x in (p[0] - r).floor().to_int()..<(p[0] + r).ceil().to_int() {
    for y in p[1].floor().to_int()..<(p[1] + self.entity_height).ceil().to_int() {
      for z in (p[2] - r).floor().to_int()..<(p[2] + r).ceil().to_int() {
        let pos = @schema.BlockPos(x, y, z)
        guard @block.lookup_by_internal_id(after(pos)) is Some(block) else { continue }
        if changed is Some(written) && !block.is_connected() && !written(pos) {
          continue
        }
        let bounds = block.bounds(face => after(face.neighbor(pos)))
        guard bounds.fits(p, self.entity_height, r, x, y, z) else {
          return Some(block.shape)
        }
      }
    }
  }
  None
}

///|
fn is_replaceable(id : UInt32) -> Bool {
  id == @schema.AIR_ID ||
  @block.lookup_by_internal_id(id).map_or(false, block => {
    block.shape is @block.Shape::Liquid
  })
}
