///|
const SMELT_TICKS : Int32 = 5 * @level.TICKS_PER_SECOND

///|
const LOG_BURN_TICKS : Int32 = 30 * @level.TICKS_PER_SECOND

///|
let furnace_glass : InventoryStack = InventoryStack::new("glass", Block)

///|
priv enum FurnaceIndex {
  Input
  Fuel
  Output
}

///|
fn FurnaceIndex::parse(index : Int32) -> FurnaceIndex? {
  match index {
    0 => Some(Input)
    1 => Some(Fuel)
    2 => Some(Output)
    _ => None
  }
}

///|
#derive(Debug)
priv struct FurnaceFuel {
  stack : InventoryStack
  ticks : Int32
}

///|
#derive(Debug)
pub struct FurnaceInventory {
  pos : @schema.BlockPos
  priv input : InventoryStack?
  priv fuel : FurnaceFuel?
  priv output : InventoryStack?
  priv burn_ticks : Int32
  priv work_ticks : Int32
}

///|
pub extend FurnaceInventory with Debug::{to_repr}

///|
pub fn FurnaceInventory::empty(pos : @schema.BlockPos) -> FurnaceInventory {
  { pos, input: None, fuel: None, output: None, burn_ticks: 0, work_ticks: 0, }
}

///|
pub fn FurnaceInventory::is_lit(self : FurnaceInventory) -> Bool {
  self.burn_ticks > 0
}

///|
pub fn FurnaceInventory::is_empty(self : FurnaceInventory) -> Bool {
  self.input is None && self.fuel is None && self.output is None && !self.is_lit()
}

///|
fn FurnaceInventory::slot(
  self : FurnaceInventory,
  index : FurnaceIndex,
) -> InventoryStack? {
  match index {
    Input => self.input
    Fuel => self.fuel.map(fuel => fuel.stack)
    Output => self.output
  }
}

///|
pub fn FurnaceInventory::slots(
  self : FurnaceInventory,
) -> ArrayView[InventoryStack?] {
  [self.slot(Input), self.slot(Fuel), self.slot(Output)]
}

///|
pub fn FurnaceInventory::progress(self : FurnaceInventory) -> Double {
  self.work_ticks.to_double() / SMELT_TICKS.to_double()
}

///|
pub fn FurnaceInventory::burn_seconds(self : FurnaceInventory) -> Double {
  self.burn_ticks.to_double() / @level.TICKS_PER_SECOND.to_double()
}

///|
fn FurnaceInventory::with_slot(
  self : FurnaceInventory,
  index : FurnaceIndex,
  slot : InventoryStack?,
) -> FurnaceInventory? {
  match index {
    Input => {
      guard slot is Some(stack) else {
        return Some({ ..self, input: None, work_ticks: 0, })
      }
      guard stack.target is KnownBlock("sand") else { return None }
      Some({ ..self, input: slot, })
    }
    Fuel => {
      guard slot is Some(stack) else { return Some({ ..self, fuel: None, }) }
      let ticks = match stack.target {
        KnownBlock("oak_planks") => 10 * @level.TICKS_PER_SECOND
        KnownBlock(name) if @block.is_log(name) => LOG_BURN_TICKS
        _ => return None
      }
      Some({ ..self, fuel: Some({ stack, ticks, }), })
    }
    Output => {
      if slot is Some(stack) && !stack.same_item(furnace_glass) {
        return None
      }
      Some({ ..self, output: slot, })
    }
  }
}

///|
fn PlayerRuntime::interact_furnace(
  self : PlayerRuntime,
  furnace : FurnaceInventory,
  index : FurnaceIndex,
  action : StorageAction,
) -> FurnaceInventory? {
  let access : StorageAccess = if index is Output {
    TakeOnly
  } else {
    ReadWrite
  }
  guard self.storage_transfer(furnace.slot(index), action, access)
    is Some(change) &&
    furnace.with_slot(index, change.stored) is Some(updated) else {
    None
  }
  let selected = self.inventory.snapshot.selected_hotbar_index
  self.inventory.set_hotbar_slot(selected, change.held)
  Some(updated)
}

///|
fn FurnaceInventory::processable_input(
  self : FurnaceInventory,
) -> InventoryStack? {
  if self.output is Some(stack) && stack.count == stack.stack_limit() {
    None
  } else {
    self.input
  }
}

///|
/// Advance to the next fuel or recipe boundary. Lit fuel burns even when
/// blocked; unfinished work stays with the sand until the slot is emptied.
pub fn FurnaceInventory::advance(
  self : FurnaceInventory,
  ticks : Int32,
) -> FurnaceInventory? {
  guard ticks > 0 else { None }
  for state = self, left = ticks; left > 0; {
    let input = state.processable_input()
    let lit = if state.is_lit() {
      state
    } else {
      guard input is Some(_) && state.fuel is Some(fuel) else {
        return if left == ticks { None } else { Some(state) }
      }
      let remaining = fuel.stack.consume_one().map(stack => { ..fuel, stack, })
      { ..state, fuel: remaining, burn_ticks: fuel.ticks, }
    }
    guard input is Some(sand) else {
      return Some({ ..lit, burn_ticks: (lit.burn_ticks - left).max(0), })
    }
    let spent = left.min(lit.burn_ticks).min(SMELT_TICKS - lit.work_ticks)
    let burn_ticks = lit.burn_ticks - spent
    let work_ticks = lit.work_ticks + spent
    if work_ticks < SMELT_TICKS {
      continue { ..lit, burn_ticks, work_ticks, }, left - spent
    }
    let count = lit.output.map_or(0, stack => stack.count) + 1
    let finished = {
      ..lit,
      input: sand.consume_one(),
      output: Some({ ..furnace_glass, count, }),
      burn_ticks,
      work_ticks: 0,
    }
    continue finished, left - spent
  } nobreak {
    Some(state)
  }
}
