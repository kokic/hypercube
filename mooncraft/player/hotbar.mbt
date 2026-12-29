///|
/// Leave the last slot empty so a new player can switch to an empty hand.
pub let hotbar_blocks : Array[@block.Block] = [
  "stone", "tnt", "classic.oak_log", "grass", "dirt", "sand", "sandstone_carved", "torch",
].map(name => @block.lookup_by_name(name).unwrap())
