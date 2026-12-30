///|
#derive(Eq)
pub(all) enum ContainerKind {
  Barrel
  Furnace
}

///|
pub fn ContainerKind::name(self : ContainerKind) -> String {
  match self {
    Barrel => "barrel"
    Furnace => "furnace"
  }
}

///|
let furnace_id : BlockId = blocks
  .iter()
  .find_first(block => block.name == ContainerKind::Furnace.name())
  .unwrap()
  .id

///|
pub fn Block::container_kind(self : Block) -> ContainerKind? {
  if self.id == furnace_id {
    Some(Furnace)
  } else if self.name == ContainerKind::Barrel.name() {
    Some(Barrel)
  } else {
    None
  }
}

///|
/// Burn state changes only the mesh appearance. The voxel carries facing,
/// and the inventory alone determines whether the fire is lit.
let lit_furnaces : Array[Block] = {
  let id = alloc_block_id()
  blocks.filter(block => block.id == furnace_id).map(cold => {
    { ..cold, id, faces: { ..cold.faces, pos_x: Some("furnace_front_on"), }, }
  })
}

///|
pub fn lit_furnace_render_id(cold : @schema.InternalID) -> @schema.InternalID {
  lit_furnaces[0].internal_id(state=@schema.decode_state(cold))
}
