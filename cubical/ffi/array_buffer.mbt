///|
#external
pub type ArrayBuffer

///|
pub extern "js" fn ArrayBuffer::byte_length(self : ArrayBuffer) -> Int32 =
  #| (buffer) => buffer.byteLength

///|
pub extern "js" fn ArrayBuffer::slice(
  self : ArrayBuffer,
  start : Int32,
  end : Int32,
) -> ArrayBuffer =
  #| (buffer, start, end) => buffer.slice(start, end)
