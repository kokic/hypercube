///|
pub(all) enum ContainerInventory {
  Barrel(BarrelInventory)
  Furnace(FurnaceInventory)
}

///|
pub fn ContainerInventory::pos(self : ContainerInventory) -> @schema.BlockPos {
  match self {
    Barrel(barrel) => barrel.pos
    Furnace(furnace) => furnace.pos
  }
}

///|
pub fn ContainerInventory::kind(self : ContainerInventory) -> @block.ContainerKind {
  match self {
    Barrel(_) => Barrel
    Furnace(_) => Furnace
  }
}

///|
pub fn ContainerInventory::is_empty(self : ContainerInventory) -> Bool {
  match self {
    Barrel(barrel) => barrel.slots().all(slot => slot is None)
    Furnace(furnace) => furnace.is_empty()
  }
}

///|
pub fn PlayerRuntime::interact_container(
  self : PlayerRuntime,
  contents : ContainerInventory,
  slot : Int32,
  action : StorageAction,
) -> ContainerInventory? {
  guard in_survival_mode(self.inventory.snapshot.game_mode) else { None }
  match contents {
    Barrel(barrel) => {
      guard BarrelIndex::parse(slot) is Some(index) else { None }
      self.interact_barrel(barrel, index, action).map(next => Barrel(next))
    }
    Furnace(furnace) => {
      guard FurnaceIndex::parse(slot) is Some(index) else { None }
      self.interact_furnace(furnace, index, action).map(next => Furnace(next))
    }
  }
}
