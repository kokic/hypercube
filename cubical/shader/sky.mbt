///|
let sky_source : String =
  #| struct VertexOut { @builtin(position) position: vec4f, @location(0) direction: vec3f };
  #| @vertex fn vs(@builtin(vertex_index) index: u32) -> VertexOut {
  #|   let p = array<vec2f, 3>(vec2f(-1, -1), vec2f(3, -1), vec2f(-1, 3));
  #|   var out: VertexOut;
  #|   out.position = vec4f(p[index], 1, 1);
  #|   // Undo the terrain projection and view rotation, ignoring camera translation.
  #|   out.direction = (vec4f(p[index] * u.params.xy, -1, 0) * u.view).xyz;
  #|   return out;
  #| }
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f {
  #|   let ray = normalize(v.direction);
  #|   let upper = mix(u.horizon.rgb, u.zenith.rgb, smoothstep(0.0, 1.0, ray.y));
  #|   let lower = mix(u.horizon.rgb, vec3f(0), smoothstep(0.0, 0.35, -ray.y));
  #|   var sky = select(lower, upper, ray.y >= 0);
  #|   // A zero sun direction marks an obscured sky (underwater or overcast).
  #|   if (dot(u.sun.xyz, u.sun.xyz) == 0.0) { return vec4f(sky, 1); }
  #|   let night = 1.0 - smoothstep(0.0, 0.65, u.params.z);
  #|   if (night > 0.0) {
  #|     let stars = skyStars(ray) * night * smoothstep(0.03, 0.28, ray.y);
  #|     sky = mix(sky, vec3f(0.86, 0.92, 1.0), stars);
  #|   }
  #|   return vec4f(skyBodies(ray, u.sun.xyz, sky), 1);
  #| }
