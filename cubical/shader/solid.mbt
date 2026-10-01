///|
let solid_source : String =
  #| struct VertexOut { @builtin(position) position: vec4f, @location(0) color: vec3f };
  #| @vertex fn vs(@location(0) position: vec3f, @location(1) color: vec3f, @location(2) normal: vec3f) -> VertexOut {
  #|   var out: VertexOut; out.position = clipPosition(u.mvp * vec4f(position, 1));
  #|   out.color = color * (0.72 + 0.20 * normal.y + 0.08 * normal.x); return out;
  #| }
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f { return vec4f(v.color, 1); }
