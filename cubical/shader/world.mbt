///|
let world_vertex_source : String =
  #| struct VertexOut {
  #|   @builtin(position) position: vec4f,
  #|   @location(0) color: vec4f, @location(1) uv: vec2f,
  #|   @location(2) worldXZ: vec2f, @location(3) fogDistance: f32,
  #| };
  #| @vertex fn vs(@location(0) position: vec3f, @location(1) color: vec4f, @location(2) uv: vec2f, @location(4) light: vec2f) -> VertexOut {
  #|   var out: VertexOut;
  #|   // Chunk vertices are already in world space. Loose items supply an affine model matrix.
  #|   var world = vec4f(position, 1);
  #|   if (u.model[3].w > 0) { world = u.model * world; }
  #|   out.position = clipPosition(u.mvp * world);
  #|   let brightness = max(light.x * u.sun.w, light.y);
  #|   out.color = vec4f(color.rgb * brightness, color.a); out.uv = uv; out.worldXZ = world.xz;
  #|   out.fogDistance = distance(world.xyz, u.camera.xyz);
  #|   return out;
  #| }

///|
let world_source : String =
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f {
  #|   let color = textureSample(tex, texSampler, v.uv);
  #|   if (u.params.z > 0.5) { return vec4f(1, 0.2, 0.2, 1); }
  #|   if (color.a * v.color.a <= 0.3) { discard; }
  #|   let fog = smoothstep(u.params.x, u.params.y, v.fogDistance);
  #|   return vec4f(mix(v.color.rgb * color.rgb, u.fog.rgb, fog), color.a * v.color.a);
  #| }
