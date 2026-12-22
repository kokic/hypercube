///|
pub extern "js" fn notify_block_changed(
  wx : Int32,
  wy : Int32,
  wz : Int32,
  id : UInt32,
) -> Unit =
  #| (wx, wy, wz, id) => {
  #|   const callback = globalThis.mcOnBlockChanged;
  #|   if (typeof callback === "function") {
  #|     callback(wx, wy, wz, id);
  #|   }
  #| }
