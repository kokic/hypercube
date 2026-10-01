///|
let common_source : String =
  #| struct Uniforms {
  #|   mvp: mat4x4f, model: mat4x4f, view: mat4x4f,
  #|   camera: vec4f, fog: vec4f, params: vec4f, tint: vec4f, grid: vec4f,
  #|   color: vec4f, material: vec4f,
  #|   right: vec4f, up: vec4f, forward: vec4f,
  #|   zenith: vec4f, horizon: vec4f, voidColor: vec4f, offset: vec4f,
  #| };
  #| @group(0) @binding(0) var<uniform> u: Uniforms;
  #| @group(1) @binding(0) var tex: texture_2d<f32>;
  #| @group(1) @binding(1) var texSampler: sampler;
  #| @group(1) @binding(2) var tintTex: texture_2d<f32>;
  #| @group(1) @binding(3) var tintSampler: sampler;
  #| // Camera matrices retain their OpenGL convention; convert clip depth once here.
  #| fn clipPosition(p: vec4f) -> vec4f { return vec4f(p.xy, (p.z + p.w) * 0.5, p.w); }
