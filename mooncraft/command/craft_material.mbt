///|
/// Consumes from a draft inventory; discard the draft on any shortfall.
fn take_craft_material(
  slots : Array[@player.HotbarSlot?],
  material : @player.HotbarSlot,
  required : Int32,
) -> Int32 {
  let stacks : Array[(Int32, @player.HotbarSlot)] = []
  for index, entry in slots {
    guard entry is Some(slot) else { continue }
    if slot.name == material.name && slot.category == material.category {
      stacks.push((index, slot))
    }
  }
  // Empty smaller stacks first so the output can reuse the freed slots.
  stacks.sort_by_key(pair => pair.1.count)
  for i = 0, needed = required; i < stacks.length() && needed > 0; {
    let (index, slot) = stacks[i]
    if slot.count > needed {
      slots[index] = Some(
        @player.HotbarSlot::new(
          slot.name,
          slot.category,
          count=slot.count - needed,
        ),
      )
      return 0
    }
    slots[index] = None
    continue i + 1, needed - slot.count
  } nobreak {
    needed
  }
}
