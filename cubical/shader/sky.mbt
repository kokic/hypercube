///|
let sky_source : String =
  #| struct VertexOut { @builtin(position) position: vec4f, @location(0) ndc: vec2f };
  #| @vertex fn vs(@builtin(vertex_index) index: u32) -> VertexOut {
  #|   let p = array<vec2f, 3>(vec2f(-1, -1), vec2f(3, -1), vec2f(-1, 3));
  #|   var out: VertexOut; out.position = vec4f(p[index], 1, 1); out.ndc = p[index]; return out;
  #| }
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f {
  #|   let ray = normalize(u.forward.xyz + u.right.xyz * (v.ndc.x * u.right.w * u.up.w) + u.up.xyz * (v.ndc.y * u.right.w));
  #|   let upper = mix(u.horizon.rgb, u.zenith.rgb, smoothstep(0.0, 1.0, ray.y));
  #|   let lower = mix(u.horizon.rgb, u.voidColor.rgb, smoothstep(0.0, 0.35, -ray.y));
  #|   return vec4f(select(lower, upper, ray.y >= 0), 1);
  #| }
