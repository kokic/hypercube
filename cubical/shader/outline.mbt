///|
let outline_source : String =
  #| @vertex fn vs(@location(0) position: vec3f) -> @builtin(position) vec4f {
  #|   return clipPosition(u.mvp * vec4f(position + u.offset.xyz, 1));
  #| }
  #| @fragment fn fs() -> @location(0) vec4f { return u.color; }
