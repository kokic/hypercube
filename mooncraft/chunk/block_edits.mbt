///|
/// Persistent overrides grouped by owning chunk. Each voxel has one stored
/// delta; generation reads only the overrides belonging to its chunk.
priv struct BlockEdits {
  chunks : @hashmap.HashMap[String, @hashmap.HashMap[String, @level.BlockDelta]]
  growing : FixedArray[Map[String, GrowingPlant]]
  containers : Map[String, @player.ContainerInventory]
  active_furnaces : @hashset.HashSet[String]
}

///|
priv struct GrowingPlant {
  pos : @schema.BlockPos
  block : @block.Block
  growth : Growth
}

///|
priv enum Growth {
  Sapling(@block.TreeSpecies)
  Berry
  Wheat
}

///|
fn BlockEdits::new() -> BlockEdits {
  {
    chunks: @hashmap.HashMap([]),
    growing: FixedArray::makei(30, _ => Map([])),
    containers: Map([]),
    active_furnaces: @hashset.HashSet([]),
  }
}

///|
fn block_edit_key(x : Int32, y : Int32, z : Int32) -> String {
  "\{x},\{y},\{z}"
}

///|
/// Air left by excavation is an override too, including after a reload.
pub fn ChunkRuntime::has_block_edit(
  self : ChunkRuntime,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  let key = @level.BlockAddress::new(self.chunk_size, x, y, z).chunk_key()
  self.edits.chunks.get(key) is Some(changes) &&
  changes.contains(block_edit_key(x, y, z))
}

///|
fn BlockEdits::record(
  self : BlockEdits,
  size : Int32,
  delta : @level.BlockDelta,
) -> Unit {
  let chunk_key = @level.BlockAddress::new(size, delta.x, delta.y, delta.z).chunk_key()
  let block_key = block_edit_key(delta.x, delta.y, delta.z)
  // Replaying the same edits restores each root to the same growth phase.
  let offset = delta.x * 7 + delta.z * 11 + delta.y
  let due = self.growing[(offset % self.growing.length()).abs()]
  match @block.lookup_by_name(delta.id) {
    Some({ shape: Plant(plant), .. } as block) => {
      let pos = @schema.BlockPos(delta.x, delta.y, delta.z)
      match plant {
        Sapling(species) => due[block_key] = { pos, block, growth: Sapling(species) }
        BerryShoot | BerryBush => due[block_key] = { pos, block, growth: Berry }
        WheatShoot | WheatSprout | WheatHead =>
          due[block_key] = { pos, block, growth: Wheat }
        RipeBerryBush | RipeWheat => due.remove(block_key)
      }
    }
    _ => due.remove(block_key)
  }
  if self.chunks.get(chunk_key) is Some(changes) {
    changes[block_key] = delta
  } else {
    let changes : @hashmap.HashMap[String, @level.BlockDelta] = @hashmap.HashMap([],
    )
    changes[block_key] = delta
    self.chunks[chunk_key] = changes
  }
}

///|
/// A saved override outside the world stays in the snapshot, but must never
/// turn chunk padding into geometry, a collision or a raycast target.
fn override_address(
  world : @level.World,
  size : Int32,
  delta : @level.BlockDelta,
) -> @level.BlockAddress? {
  guard world.can_edit_block(delta.x, delta.y, delta.z) else { None }
  Some(@level.BlockAddress::new(size, delta.x, delta.y, delta.z))
}

///|
fn BlockEdits::apply(
  self : BlockEdits,
  world : @level.World,
  size : Int32,
  chunk_key : String,
  data : Array[UInt32],
) -> Unit {
  guard self.chunks.get(chunk_key) is Some(changes) else { () }
  for delta in changes.values() {
    guard override_address(world, size, delta) is Some(address) else { continue }
    data[address.index(size)] = @block.name_to_internal_id(delta.id)
  }
}

///|
fn BlockEdits::snapshot(self : BlockEdits) -> Array[@level.BlockDelta] {
  let deltas : Array[@level.BlockDelta] = []
  for changes in self.chunks.values() {
    for delta in changes.values() {
      deltas.push(delta)
    }
  }
  deltas
}
