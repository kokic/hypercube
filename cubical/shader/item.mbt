///|
let item_source : String =
  #| struct VertexOut { @builtin(position) position: vec4f, @location(0) color: vec4f, @location(1) uv: vec2f };
  #| @vertex fn vs(@location(0) position: vec3f, @location(1) color: vec4f, @location(2) uv: vec2f, @location(3) normal: vec3f) -> VertexOut {
  #|   var out: VertexOut; out.position = clipPosition(u.mvp * vec4f(position, 1));
  #|   out.color = vec4f(color.rgb * (max(dot(vec3f(0.4, 1, 0.7), normalize(normal)), 0.0) + 0.2), color.a);
  #|   out.uv = uv; return out;
  #| }
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f {
  #|   let color = textureSample(tex, texSampler, v.uv);
  #|   if (color.a == 0) { discard; } let result = v.color * color; return vec4f(result.rgb * result.a, result.a);
  #| }
