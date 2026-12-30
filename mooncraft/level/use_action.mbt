///|
fn can_break_block(internal_id : UInt32) -> Bool {
  if internal_id == @schema.AIR_ID {
    false
  } else {
    @block.lookup_by_internal_id(internal_id).map_or(false, block => {
      block.is_selectable()
    })
  }
}

///|
/// Apply world effects in order and return the chunk keys needing remeshing.
pub fn BlockInteraction::apply_use_action(
  self : BlockInteraction,
  action : @item.UseAction,
) -> Array[String] {
  match action {
    @item.UseAction::Batch(actions) => {
      let out : Array[String] = []
      for sub in actions {
        for key in self.apply_use_action(sub) {
          out.push(key)
        }
      }
      out
    }
    @item.UseAction::BreakBlock(pos) => {
      guard self.block_at(pos) is Some(id) else { [] }
      guard can_break_block(id) else { [] }
      self.set_block_id(pos, @schema.AIR_ID).unwrap_or([])
    }
  }
}
