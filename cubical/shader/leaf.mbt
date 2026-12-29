///|
let leaf_source : String =
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f {
  #|   let color = textureSample(tex, texSampler, v.uv);
  #|   let uv = ((v.worldXZ - u.grid.xy) / max(u.tint.w, 1.0) + 0.5) * u.grid.zw;
  #|   let biomeTint = textureSample(tintTex, tintSampler, clamp(uv, vec2f(0), vec2f(1))).rgb;
  #|   if (u.params.z > 0.5) { return vec4f(1, 0.2, 0.2, 1); }
  #|   if (color.a * v.color.a <= 0.3) { discard; }
  #|   let tint = select(u.tint.rgb, biomeTint, u.tint.w > 0);
  #|   let fog = smoothstep(u.params.x, u.params.y, v.fogDistance);
  #|   let alpha = color.a * v.color.a;
  #|   let rgb = mix(v.color.rgb * color.rgb * tint, u.fog.rgb, fog);
  #|   return vec4f(rgb * select(1.0, alpha, u.material.w > 0), alpha);
  #| }
