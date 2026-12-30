///|
const SMELT_TICKS : Int32 = 5 * @level.TICKS_PER_SECOND

///|
pub struct FurnaceFuelRule {
  material : CraftMaterial
  ticks : Int32
}

///|
pub let furnace_fuels : ReadOnlyArray[FurnaceFuelRule] = [
  {
    material: Exact(InventoryStack::new("classic.coal_ore", Block)),
    ticks: 60 * @level.TICKS_PER_SECOND,
  },
  {
    material: Exact(InventoryStack::new("oak_planks", Block)),
    ticks: 10 * @level.TICKS_PER_SECOND,
  },
  { material: AnyLog, ticks: 30 * @level.TICKS_PER_SECOND, },
]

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
  priv input : FurnaceInput?
  priv fuel : FurnaceFuel?
  priv output : InventoryStack?
  priv burn_ticks : Int32
}

///|
pub extend FurnaceInventory with Debug::{to_repr}

///|
pub fn FurnaceInventory::empty(pos : @schema.BlockPos) -> FurnaceInventory {
  { pos, input: None, fuel: None, output: None, burn_ticks: 0, }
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
    Input => self.input.map(FurnaceInput::stack)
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
fn FurnaceInventory::work_ticks(self : FurnaceInventory) -> Int32 {
  self.input.map_or(0, input => input.work_ticks)
}

///|
pub fn FurnaceInventory::progress(self : FurnaceInventory) -> Double {
  self.work_ticks().to_double() / SMELT_TICKS.to_double()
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
      guard slot is Some(stack) else { return Some({ ..self, input: None, }) }
      FurnaceInput::parse(stack, self.input).map(input => {
        ..self,
        input: Some(input),
      })
    }
    Fuel => {
      guard slot is Some(stack) else { return Some({ ..self, fuel: None, }) }
      guard furnace_fuels.iter().find_first(rule => rule.material.matches(stack))
        is Some(rule) else { None }
      Some({ ..self, fuel: Some({ stack, ticks: rule.ticks, }), })
    }
    Output => Some({ ..self, output: slot, })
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
  self.set_hotbar_slot(selected, change.held)
  Some(updated)
}

///|
/// Advance to the next fuel or recipe boundary. Lit fuel burns even when
/// blocked; unfinished work stays with the current material, not the slot.
pub fn FurnaceInventory::advance(
  self : FurnaceInventory,
  ticks : Int32,
) -> FurnaceInventory? {
  guard ticks > 0 else { None }
  for state = self, left = ticks; left > 0; {
    let batch = state.batch()
    let lit = if state.is_lit() {
      state
    } else {
      guard batch is Some(_) && state.fuel is Some(fuel) else {
        return if left == ticks { None } else { Some(state) }
      }
      let remaining = fuel.stack.consume_one().map(stack => { ..fuel, stack, })
      { ..state, fuel: remaining, burn_ticks: fuel.ticks, }
    }
    guard batch is Some({ input, output, }) else {
      return Some({ ..lit, burn_ticks: (lit.burn_ticks - left).max(0), })
    }
    let spent = left.min(lit.burn_ticks).min(SMELT_TICKS - input.work_ticks)
    let burn_ticks = lit.burn_ticks - spent
    let work_ticks = input.work_ticks + spent
    if work_ticks < SMELT_TICKS {
      let pending = Some({ ..input, work_ticks, })
      continue { ..lit, input: pending, burn_ticks, }, left - spent
    }
    let remaining = if input.count == 1 {
      None
    } else {
      Some({ ..input, count: input.count - 1, work_ticks: 0, })
    }
    let finished = { ..lit, input: remaining, output: Some(output), burn_ticks, }
    continue finished, left - spent
  } nobreak {
    Some(state)
  }
}
