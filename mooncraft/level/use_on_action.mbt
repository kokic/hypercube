///|
fn resolve_block_internal_id(name : String) -> UInt32? {
  @block.lookup_by_name(name).map(block => block.internal_id())
}

///|
pub enum UseOnResult {
  /// The added shape may be just one half of a merged voxel.
  Placed(added~ : @schema.InternalID, face~ : @geometry.FaceName)
  Replaced(held_item~ : @item.Item?)
  Picked(@item.Item)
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
    x : Int32,
    y : Int32,
    z : Int32,
    id : @schema.InternalID,
    result : UseOnResult,
  ) -> Array[UseOnChange] {
    let position = @schema.BlockPos(x, y, z)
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
    @item.UseOnAction::EmptyHand(wx~, wy~, wz~, face~) => {
      guard self.block_at(wx, wy, wz).bind(@block.lookup_by_internal_id)
        is Some(block) else {
        []
      }
      if block.shape is Plant(RipeBerryBush) {
        let berries = @item.lookup_by_name("sweet_berries").unwrap()
        return commit(
          wx,
          wy,
          wz,
          block.internal_id(state=0),
          Picked(berries),
        )
      }
      guard block.reoriented(face, wx, wz, self.player_pos) is Some(id) else {
        []
      }
      commit(wx, wy, wz, id, Replaced(held_item=None))
    }
    @item.UseOnAction::ReplaceBlock(
      wx~,
      wy~,
      wz~,
      expected~,
      block~,
      held_item~,
      require_above_air~,
    ) => {
      guard self.block_at(wx, wy, wz).bind(@block.lookup_by_internal_id)
        is Some(current) else {
        []
      }
      guard expected.matches(current.name) else { [] }
      guard !require_above_air || self.is_air_at(wx, wy + 1, wz) else { [] }
      guard resolve_block_internal_id(block) is Some(id) else { [] }
      let item = match held_item {
        None => None
        Some(name) => {
          guard @item.lookup_by_name(name) is Some(item) else { return [] }
          Some(item)
        }
      }
      commit(wx, wy, wz, id, Replaced(held_item=item))
    }
    @item.UseOnAction::PlaceBlock(
      target_wx~,
      target_wy~,
      target_wz~,
      face~,
      name~,
      require_air~,
      click~,
    ) => {
      guard @block.lookup_by_name(name) is Some(base) else { [] }
      guard self.block_at(target_wx, target_wy, target_wz) is Some(target) &&
        base.can_place_on(target, face) else {
        []
      }
      let base_id = base.internal_id()
      let target_merge = @block.merge_slab_on_face(base_id, target, face)
      let (wx, wy, wz, internal_id, added) = if target_merge
        is Some((merged, half)) {
        (target_wx, target_wy, target_wz, merged, half)
      } else {
        let (dx, dy, dz) = face.normal()
        let place_wx = target_wx + dx
        let place_wy = target_wy + dy
        let place_wz = target_wz + dz
        guard self.block_at(place_wx, place_wy, place_wz) is Some(existing) else {
          return []
        }
        guard !(base.shape is Plant(_)) || existing == @schema.AIR_ID else {
          return []
        }
        let placement_state = @block.compute_placement_state(
          base_id,
          [target_wx, target_wy, target_wz],
          [place_wx, place_wy, place_wz],
          player_pos=self.player_pos,
          click~,
        )
        let placed = @schema.encode_variant(
          @schema.decode_block_id(base_id),
          placement_state,
        )
        let resolved = match @block.merge_slab_halves(placed, existing) {
          Some(merged) => merged
          None if !require_air || is_replaceable(existing) => placed
          None => return []
        }
        (place_wx, place_wy, place_wz, resolved, placed)
      }
      // The door writer checks both cells against the same actor together.
      guard base.shape is Door(_) || self.fits(internal_id, wx, wy, wz) else {
        []
      }
      commit(wx, wy, wz, internal_id, Placed(added~, face~))
    }
  }
}
