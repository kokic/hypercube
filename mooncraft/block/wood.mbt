///|
pub struct WoodFamily {
  priv stem : String
  priv texture : String
  log : String
  planks : String
  stairs : String
  fence : String
  fence_gate : String
  trapdoor : String
  door : String
}

///|
fn WoodFamily::new(stem : String) -> WoodFamily {
  let planks = "\{stem}_planks"
  {
    stem,
    texture: "classic/\{planks}",
    log: "classic.\{stem}_log",
    planks,
    stairs: "\{stem}_stairs",
    fence: "\{stem}_fence",
    fence_gate: "\{stem}_fence_gate",
    trapdoor: "\{stem}_trapdoor",
    door: "\{stem}_door",
  }
}

///|
let oak_wood : WoodFamily = WoodFamily::new("oak")

///|
let dark_oak_wood : WoodFamily = WoodFamily::new("dark_oak")

///|
let birch_wood : WoodFamily = WoodFamily::new("birch")

///|
let acacia_wood : WoodFamily = WoodFamily::new("acacia")

///|
let jungle_wood : WoodFamily = WoodFamily::new("jungle")

///|
let spruce_wood : WoodFamily = WoodFamily::new("spruce")

///|
let additional_woods : ReadOnlyArray[WoodFamily] = [
  dark_oak_wood, birch_wood, acacia_wood, jungle_wood, spruce_wood,
]

///|
/// Log registration order is part of the block ID layout.
pub let wood_families : ReadOnlyArray[WoodFamily] = ReadOnlyArray::from_iter(
  Iter::singleton(oak_wood).concat(additional_woods.iter()),
)

///|
pub fn TreeSpecies::wood(self : TreeSpecies) -> WoodFamily {
  match self {
    Oak => oak_wood
    Birch => birch_wood
    Spruce => spruce_wood
    Acacia => acacia_wood
    Jungle => jungle_wood
    DarkOak => dark_oak_wood
  }
}

///|
pub fn is_log(name : @schema.UniqueID) -> Bool {
  wood_families.any(wood => wood.log == name)
}

///|
pub fn is_planks(name : @schema.UniqueID) -> Bool {
  wood_families.any(wood => wood.planks == name)
}

///|
fn WoodFamily::create_logs(self : WoodFamily) -> Array[Block] {
  let side = "classic/\{self.stem}_log"
  create_facing_group(self.log, ["\{side}_top", side], facing=Axis)
}

///|
fn WoodFamily::create_planks(self : WoodFamily) -> Block {
  Block::create(self.planks, [self.texture])
}

///|
fn WoodFamily::create_stairs(self : WoodFamily) -> Array[Block] {
  let id = alloc_block_id()
  @genus.stairs.map(stair => {
    let state = stair.state()
    Block::unsafe_create_with_specified_id(
      stair.unique_name(self.stairs),
      [self.texture],
      id,
      state~,
      shape=Stairs(stair),
      facing=Horizontal,
      category=if state == 0 { @item.Block } else { @item.None },
      occlusion_cull=false,
      same_block_cull=false,
      opacity=0,
    )
  })
}

///|
fn WoodFamily::create_fence(self : WoodFamily) -> Block {
  Block::create(
    self.fence,
    [self.texture],
    shape=Fence,
    occlusion_cull=false,
    same_block_cull=false,
    opacity=0,
  )
}

///|
fn WoodFamily::create_fence_gate(self : WoodFamily) -> Array[Block] {
  create_panel_group(self.fence_gate, [self.texture], panel => FenceGate(panel))
}

///|
fn WoodFamily::create_trapdoor(self : WoodFamily) -> Array[Block] {
  create_panel_group(self.trapdoor, [self.texture], panel => Trapdoor(panel))
}

///|
fn WoodFamily::create_door(self : WoodFamily) -> Array[Block] {
  create_door_group(self.door, [self.texture])
}
