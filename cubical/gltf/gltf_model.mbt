///|
priv struct GltfNode {
  name : String
  mesh : Int32
  children : Array[Int32]
  translation : Array[Double]
  rotation : Array[Double]
  scale : Array[Double]
  matrix : @ffi.Float32Array?
}

///|
priv struct GltfMesh {
  primitives : Array[GltfPrimitiveInstance]
}

///|
priv struct GltfMaterial {
  name : String?
  texture_index : Int32
  mut texture : @webgpu.Texture
  mut has_texture : Bool
  factor_r : Float
  factor_g : Float
  factor_b : Float
  factor_a : Float
  alpha_mode : String
  alpha_cutoff : Float
  double_sided : Bool
}

///|
priv struct GltfAnimationChannel {
  node : Int32
  path : String
  interpolation : String
  input : @ffi.Float32Array
  output : @ffi.Float32Array
}

///|
priv struct GltfAnimation {
  name : String
  duration : Float
  channels : Array[GltfAnimationChannel]
}

///|
priv struct GltfAsset {
  nodes : Array[GltfNode]
  node_targets : Map[String, Int32]
  meshes : Array[GltfMesh]
  roots : Array[Int32]
  materials : Array[GltfMaterial]
  animations : Array[GltfAnimation]
}

///|
#derive(Eq, Debug)
pub(all) enum AnimationRequest {
  Named(String)
  Once(String, String)
}

///|
priv struct PendingGltfEntity {
  config : GltfEntityConfig
  requests : Array[AnimationRequest]
}

///|
enum GltfAssetSlot {
  Loading(Array[PendingGltfEntity])
  Ready(GltfAsset)
  Failed
}

///|
priv struct GltfTextureWaiter {
  entity_id : String?
  on_load : (@webgpu.Texture) -> Unit
}

///|
enum GltfTextureSlot {
  LoadingTexture(Array[GltfTextureWaiter])
  ReadyTexture(@webgpu.Texture)
  FailedTexture
}

///|
struct GltfInstance {
  id : String
  asset : GltfAsset
  model : @ffi.Float32Array
  model_position : Array[Double]
  model_rotation : Array[Double]
  model_scale : Array[Double]
  base_model_rotation : Array[Double]
  node_local : Array[@ffi.Float32Array]
  node_world : Array[@ffi.Float32Array]
  mut animation_index : Int32
  mut animation_time : Float
  animation_speed : Float
  animation_looped : Bool
  one_shot : (String, String)?
  mut return_to : Int32?
  blend : GltfAnimationBlend?
  mut default_texture : @webgpu.Texture?
  texture_by_index : @hashmap.HashMap[Int32, @webgpu.Texture]
  texture_by_name : @hashmap.HashMap[String, @webgpu.Texture]
}

///|
pub struct GltfRenderer {
  sample_light : ((Double, Double, Double) -> Float)?
  gpu : @webgpu.RenderContext
  white_texture : @webgpu.Texture
  assets : @hashmap.HashMap[(String, String?), GltfAssetSlot]
  textures : @hashmap.HashMap[String, GltfTextureSlot]
  instances : Array[GltfInstance]
}
