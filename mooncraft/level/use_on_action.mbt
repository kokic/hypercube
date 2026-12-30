///|
fn resolve_block_internal_id(name : String) -> UInt32? {
  @block.lookup_by_name(name).map(block => block.internal_id())
}

///|
pub enum UseOnResult {
  /// The added shape may be just one half of a merged voxel.
  Placed(added~ : @schema.InternalID, face~ : @geometry.FaceName)
  Replaced(held_item~ : @item.Item?)
}

///|
pub struct UseOnChange {
  position : @schema.BlockPos
  id : @schema.InternalID
  result : UseOnResult
}

///|
/// A placement consumes one item on success, even when the chunk writer
/// must reserve multiple cells. Commit before resolving the next action.
pub fn BlockInteraction::apply_use_on_action(
  self : BlockInteraction,
  action : @item.UseOnAction,
  write : (@schema.BlockPos, @schema.InternalID) -> Bool,
) -> Array[UseOnChange] {
  fn commit(
    position : @schema.BlockPos,
    id : @schema.InternalID,
    result : UseOnResult,
  ) -> Array[UseOnChange] {
    guard write(position, id) else { [] }
    [{ position, id, result, }]
  }

  match action {
    @item.UseOnAction::None => []
    @item.UseOnAction::Batch(actions) => {
      let changes : Array[UseOnChange] = []
      for sub in actions {
        changes.append(self.apply_use_on_action(sub, write))
      }
      changes
    }
    @item.UseOnAction::EmptyHand(pos, face) => {
      guard self.block_at(pos).bind(@block.lookup_by_internal_id) is Some(block) else {
        []
      }
      guard block.reoriented(face, pos, self.player_pos) is Some(id) else { [] }
      commit(pos, id, Replaced(held_item=None))
    }
    @item.UseOnAction::Sow(soil) => {
      let pos = @geometry.FaceName::PosY.neighbor(soil)
      guard self.block_at(pos) == Some(@schema.AIR_ID) &&
        irrigated_farmland_at(self.chunk_map, self.size, soil) else { [] }
      let shoot = @block.lookup_by_name("wheat_shoot").unwrap().internal_id()
      commit(pos, shoot, Placed(added=shoot, face=PosY))
    }
    @item.UseOnAction::ReplaceBlock(
      pos~,
      expected~,
      block~,
      held_item~,
      require_above_air~,
    ) => {
      guard self.block_at(pos).bind(@block.lookup_by_internal_id)
        is Some(current) else {
        []
      }
      guard expected.matches(current.name) else { [] }
      guard !require_above_air ||
        self.block_at(@geometry.FaceName::PosY.neighbor(pos)) ==
        Some(@schema.AIR_ID) else {
        []
      }
      guard resolve_block_internal_id(block) is Some(id) else { [] }
      let item = match held_item {
        None => None
        Some(name) => {
          guard @item.lookup_by_name(name) is Some(item) else { return [] }
          Some(item)
        }
      }
      commit(pos, id, Replaced(held_item=item))
    }
    @item.UseOnAction::PlaceBlock(target~, face~, name~, click~) => {
      guard @block.lookup_by_name(name) is Some(base) else { [] }
      guard self.block_at(target) is Some(support) else { [] }
      fn place(
        pos : @schema.BlockPos,
        id : @schema.InternalID,
        added : @schema.InternalID,
      ) -> Array[UseOnChange] {
        // The door writer checks both cells against the same actor together.
        guard base.shape is Door(_) || self.fits(id, pos.x, pos.y, pos.z) else {
          []
        }
        commit(pos, id, Placed(added~, face~))
      }

      if base.merge_slab_on_face(support, face) is Some((merged, half)) {
        return place(target, merged, half)
      }
      let pos = face.neighbor(target)
      guard self.block_at(pos) is Some(existing) else { [] }
      guard !(base.shape is Plant(_)) || existing == @schema.AIR_ID else { [] }
      guard base.placed_id(support, face, pos, self.player_pos, click) is Some(added) else {
        []
      }
      let id = match @block.merge_slab_halves(added, existing) {
        Some(merged) => merged
        None if is_replaceable(existing) => added
        None => return []
      }
      place(pos, id, added)
    }
  }
}
