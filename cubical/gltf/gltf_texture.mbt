///|
pub extern "js" fn create_white_texture(
  gpu : @webgpu.RenderContext,
) -> @webgpu.Texture =
  #| (gpu) => gpu.white

///|
/// glTF sampler enums are part of the asset format, translated by the GPU backend.
pub extern "js" fn create_texture_from_image(
  gpu : @webgpu.RenderContext,
  image : @ffi.JsValue,
  min_filter : Int32,
  mag_filter : Int32,
  wrap_s : Int32,
  wrap_t : Int32,
) -> @webgpu.Texture =
  #| (gpu, image, min, mag, wrapS, wrapT) => gpu.textureImage(image, min, mag, wrapS, wrapT)
