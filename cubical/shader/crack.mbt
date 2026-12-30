///|
let crack_source : String =
  #| struct VertexOut {
  #|   @builtin(position) @invariant position: vec4f,
  #|   @location(0) opacity: f32, @location(1) uv: vec2f,
  #|   @location(2) crackUV: vec2f, @location(3) fogDistance: f32,
  #| };
  #| @vertex fn vs(@location(0) position: vec3f, @location(1) color: vec4f,
  #|               @location(2) uv: vec2f, @location(3) faceUV: vec2f) -> VertexOut {
  #|   var out: VertexOut;
  #|   let world = worldPoint(position);
  #|   out.position = clipPosition(u.mvp * world);
  #|   out.opacity = color.a;
  #|   out.uv = uv;
  #|   out.crackUV = mix(u.grid.xy, u.grid.zw, faceUV);
  #|   out.fogDistance = distance(world.xyz, u.camera.xyz);
  #|   return out;
  #| }
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f {
  #|   let alpha = textureSample(tex, texSampler, v.uv).a;
  #|   let crack = textureSample(tex, texSampler, v.crackUV);
  #|   let visible = select(blockVisible(alpha, v.opacity), leafVisible(alpha, v.opacity), u.material.x > 0);
  #|   // The unmarked texels in these grayscale masks have alpha 1/255, not zero.
  #|   if (!visible || crack.a < 0.5) { discard; }
  #|   let fog = smoothstep(u.params.x, u.params.y, v.fogDistance);
  #|   return vec4f(0, 0, 0, (1.0 - crack.r) * (1.0 - fog));
  #| }
