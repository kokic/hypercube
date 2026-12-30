///|
pub(all) enum CraftMaterial {
  Exact(InventoryStack)
  AnyLog(Int32)
  AnyPlanks(Int32)
  AnyLeaves(Int32)
  AnyGrass(Int32)
}

///|
pub fn CraftMaterial::name(self : CraftMaterial) -> String {
  match self {
    Exact(stack) => stack.target.name()
    AnyLog(_) => "any_log"
    AnyPlanks(_) => "any_planks"
    AnyLeaves(_) => "any_leaves"
    AnyGrass(_) => "any_grass"
  }
}

///|
pub fn CraftMaterial::count(self : CraftMaterial) -> Int32 {
  match self {
    Exact(stack) => stack.count
    AnyLog(n) | AnyPlanks(n) | AnyLeaves(n) | AnyGrass(n) => n
  }
}

///|
fn CraftMaterial::matches(self : CraftMaterial, stack : InventoryStack) -> Bool {
  match self {
    Exact(material) => stack.same_item(material)
    AnyLog(_) => stack.target is KnownBlock(name) && @block.is_log(name)
    AnyPlanks(_) => stack.target is KnownBlock(name) && @block.is_planks(name)
    AnyLeaves(_) =>
      stack.target is KnownBlock(name) &&
      @block.lookup_by_name(name)
      is Some({ category: Block, material: TintedLeaf, .. })
    AnyGrass(_) => stack.target is KnownBlock(name) && @block.is_grass(name)
  }
}

///|
priv struct MaterialStack {
  index : Int32
  stack : InventoryStack
}

///|
priv struct MaterialSupply {
  stacks : Array[MaterialStack]
  available : Int32
}

///|
fn CraftMaterial::supply(
  self : CraftMaterial,
  slots : FixedArray[InventoryStack?],
) -> MaterialSupply {
  let stacks : Array[MaterialStack] = []
  for index, entry in slots {
    if entry is Some(stack) && self.matches(stack) {
      stacks.push({ index, stack, })
    }
  }
  {
    stacks,
    available: stacks.fold(init=0, (n, entry) => n + entry.stack.count),
  }
}

///|
fn MaterialSupply::take(
  self : MaterialSupply,
  slots : FixedArray[InventoryStack?],
  required : Int32,
) -> Unit {
  // Empty smaller stacks first so the output can reuse the freed slots.
  self.stacks.sort_by_key(entry => entry.stack.count)
  for i = 0, needed = required; needed > 0; {
    let { index, stack, } = self.stacks[i]
    if stack.count > needed {
      slots[index] = Some({ ..stack, count: stack.count - needed, })
      return
    }
    slots[index] = None
    continue i + 1, needed - stack.count
  }
}
