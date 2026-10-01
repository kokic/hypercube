///|
let gltf_source : String =
  #| struct VertexOut { @builtin(position) position: vec4f, @location(0) normal: vec3f, @location(1) uv: vec2f, @location(2) fogDistance: f32 };
  #| @vertex fn vs(@location(0) position: vec3f, @location(1) normal: vec3f, @location(2) uv: vec2f) -> VertexOut {
  #|   let world = u.model * vec4f(position, 1);
  #|   // Cofactor columns / determinant are the inverse-transpose normal matrix.
  #|   let a = u.model[0].xyz; let b = u.model[1].xyz; let c = u.model[2].xyz;
  #|   let n = mat3x3f(cross(b, c), cross(c, a), cross(a, b));
  #|   var out: VertexOut; out.position = clipPosition(u.mvp * world);
  #|   out.normal = (n * normal) / dot(a, cross(b, c)); out.uv = uv;
  #|   out.fogDistance = length((u.view * world).xyz); return out;
  #| }
  #| @fragment fn fs(v: VertexOut, @builtin(front_facing) front: bool) -> @location(0) vec4f {
  #|   let sampled = textureSample(tex, texSampler, v.uv);
  #|   var base = select(vec4f(1), sampled, u.material.x > 0) * u.color;
  #|   if (u.material.y > 0 && base.a < u.material.z) { discard; }
  #|   if (u.params.z < 0.5) { base.a = 1; } else if (base.a <= 0) { discard; }
  #|   let normal = select(-normalize(v.normal), normalize(v.normal), front);
  #|   let lit = max(dot(normal, normalize(vec3f(0.35, 0.75, 0.25))), 0.0) * 0.6 + 0.4;
  #|   let fog = smoothstep(u.params.x, u.params.y, v.fogDistance);
  #|   return vec4f(mix(base.rgb * lit * u.material.w, u.fog.rgb, fog), base.a);
  #| }
