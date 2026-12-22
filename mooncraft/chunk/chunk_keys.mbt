///|
fn section_key(chunk_key : String, x : Int32, y : Int32, z : Int32) -> String {
  "\{chunk_key}|\{x},\{y},\{z}"
}

///|
fn chunk_key_by_world(
  size : Int32,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> String {
  @level.chunk_key_by_chunk_xyz(
    @util.floor_div(wx, size),
    @util.floor_div(wy, size),
    @util.floor_div(wz, size),
  )
}

///|
fn chunk_column_key_by_world(size : Int32, wx : Int32, wz : Int32) -> String {
  @level.chunk_column_key_by_chunk_xz(
    @util.floor_div(wx, size),
    @util.floor_div(wz, size),
  )
}
