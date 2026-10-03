///|
let solid_source : String =
  #| @group(2) @binding(0) var shadowMap: texture_depth_2d;
  #| @group(2) @binding(1) var shadowSampler: sampler_comparison;
  #| struct VertexOut {
  #|   @builtin(position) position: vec4f,
  #|   @location(0) color: vec3f,
  #|   @location(1) normal: vec3f,
  #|   @location(2) lightPosition: vec4f,
  #| };
  #| @vertex fn vs(@location(0) position: vec3f, @location(1) color: vec3f, @location(2) normal: vec3f) -> VertexOut {
  #|   var out: VertexOut; out.position = clipPosition(u.mvp * vec4f(position, 1));
  #|   out.color = color; out.normal = normal;
  #|   // Offset the receiver slightly along its face to avoid self-shadowing.
  #|   out.lightPosition = clipPosition(u.view * vec4f(position + normal * 0.015, 1));
  #|   return out;
  #| }
  #| fn sunlightVisibility(lightPosition: vec4f) -> f32 {
  #|   let p = lightPosition.xyz / lightPosition.w;
  #|   let uv = vec2f(p.x * 0.5 + 0.5, 0.5 - p.y * 0.5);
  #|   if (any(uv < vec2f(0)) || any(uv > vec2f(1)) || p.z < 0 || p.z > 1) { return 1; }
  #|   let texel = 1.0 / vec2f(textureDimensions(shadowMap));
  #|   var visibility = 0.0;
  #|   for (var y = -1; y <= 1; y++) {
  #|     for (var x = -1; x <= 1; x++) {
  #|       visibility += textureSampleCompareLevel(shadowMap, shadowSampler, uv + vec2f(f32(x), f32(y)) * texel, p.z);
  #|     }
  #|   }
  #|   return visibility / 9.0;
  #| }
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f {
  #|   let normal = normalize(v.normal);
  #|   let ambient = mix(vec3f(0.30, 0.28, 0.25), vec3f(0.53, 0.60, 0.70), normal.y * 0.5 + 0.5);
  #|   let diffuse = max(dot(normal, u.right.xyz), 0.0);
  #|   let sunlight = vec3f(1.0, 0.93, 0.82) * (0.64 * diffuse * sunlightVisibility(v.lightPosition));
  #|   return vec4f(v.color * (ambient + sunlight), 1);
  #| }

///|
let solid_shadow_source : String =
  #| @vertex fn vs(@location(0) position: vec3f) -> @builtin(position) vec4f {
  #|   return clipPosition(u.mvp * vec4f(position, 1));
  #| }
