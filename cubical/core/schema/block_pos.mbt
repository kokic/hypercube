///|
#derive(Debug, Eq)
pub struct BlockPos {
  x : Int32
  y : Int32
  z : Int32
}

///|
pub extend BlockPos with Debug::{to_repr}

///|
pub fn BlockPos::BlockPos(x : Int32, y : Int32, z : Int32) -> BlockPos {
  BlockPos::{ x, y, z, }
}
