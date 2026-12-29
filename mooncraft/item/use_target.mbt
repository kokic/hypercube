///|
/// Resolved once when an item enters the inventory. An empty hand is None.
pub(all) enum UseTarget {
  KnownItem(Item)
  KnownBlock(@schema.UniqueID)
}

///|
pub fn UseTarget::name(self : UseTarget) -> @schema.UniqueID {
  match self {
    KnownItem(item) => item.name
    KnownBlock(name) => name
  }
}

///|
pub fn UseTarget::category(self : UseTarget) -> Category {
  match self {
    KnownItem(_) => Item
    KnownBlock(_) => Block
  }
}

///|
pub impl Debug for UseTarget with fn to_repr(self) {
  Debug::to_repr((self.category().tag(), self.name()))
}
