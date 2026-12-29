///|
let water_source : String =
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f {
  #|   let color = textureSample(tex, texSampler, v.uv);
  #|   let cell = floor((v.worldXZ - u.grid.xy) / max(u.tint.w, 1.0) + 0.5);
  #|   let uv = clamp((cell + 0.5) * u.grid.zw, vec2f(0), vec2f(1));
  #|   let biomeTint = textureSample(tintTex, tintSampler, uv).rgb;
  #|   if (color.a <= 0.01) { discard; }
  #|   let tint = select(vec3f(0.25, 0.46, 0.90), biomeTint, u.tint.w > 0);
  #|   let fog = smoothstep(u.params.x, u.params.y, v.fogDistance);
  #|   let alpha = clamp(color.a * v.color.a * mix(1.0, 1.35, u.params.w), 0.0, 0.82);
  #|   return vec4f(mix(v.color.rgb * color.rgb * tint, u.fog.rgb, fog), alpha);
  #| }
