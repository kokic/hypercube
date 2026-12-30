///|
let block_surface_source : String =
  #| fn worldPoint(position: vec3f) -> vec4f {
  #|   // Chunk vertices are already in world space. Loose items supply an affine model matrix.
  #|   let point = vec4f(position, 1);
  #|   if (u.model[3].w > 0) { return u.model * point; }
  #|   return point;
  #| }
  #| fn blockVisible(alpha: f32, opacity: f32) -> bool { return alpha * opacity > 0.3; }
  #| fn leafVisible(alpha: f32, opacity: f32) -> bool { return alpha != 0.0 && opacity > 0.3; }

///|
let world_vertex_source : String =
  #| @group(2) @binding(0) var heldLight: texture_3d<u32>;
  #| fn heldLightLevel(sampleCell: f32) -> u32 {
  #|   let size = i32(u.offset.w);
  #|   if (size == 0) { return 0u; }
  #|   let bits = u32(sampleCell);
  #|   let cell = vec3i(vec3u(bits, bits >> 8u, bits >> 16u) & vec3u(255u)) - vec3i(1);
  #|   let p = cell + vec3i(u.offset.xyz);
  #|   if (any(p < vec3i(0)) || any(p >= vec3i(size))) { return 0u; }
  #|   // Volume rows run along X, with Z rows per Y slice.
  #|   return textureLoad(heldLight, p.xzy, 0).r;
  #| }
  #| struct VertexOut {
  #|   @builtin(position) @invariant position: vec4f,
  #|   @location(0) color: vec4f, @location(1) uv: vec2f,
  #|   @location(2) worldXZ: vec2f, @location(3) fogDistance: f32,
  #| };
  #| @vertex fn vs(@location(0) position: vec3f, @location(1) color: vec4f, @location(2) uv: vec2f, @location(4) light: vec2f) -> VertexOut {
  #|   var out: VertexOut;
  #|   let world = worldPoint(position);
  #|   out.position = clipPosition(u.mvp * world);
  #|   let levels = u32(light.x);
  #|   let sky = lightScale[levels & 15u] * u.sun.w;
  #|   let torch = max(levels >> 4u, heldLightLevel(light.y));
  #|   let brightness = max(sky, lightScale[torch]);
  #|   out.color = vec4f(color.rgb * brightness, color.a); out.uv = uv; out.worldXZ = world.xz;
  #|   out.fogDistance = distance(world.xyz, u.camera.xyz);
  #|   return out;
  #| }

///|
let world_source : String =
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f {
  #|   let color = textureSample(tex, texSampler, v.uv);
  #|   if (u.params.z > 0.5) { return vec4f(1, 0.2, 0.2, 1); }
  #|   if (!blockVisible(color.a, v.color.a)) { discard; }
  #|   let fog = smoothstep(u.params.x, u.params.y, v.fogDistance);
  #|   return vec4f(mix(v.color.rgb * color.rgb, u.fog.rgb, fog), color.a * v.color.a);
  #| }
