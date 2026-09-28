///|
/// Pure vertex-color rendering; no texture coordinates, samplers or atlas.
pub let solid_vertex_shader : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec3 aPosition;
  #|in vec3 aColor;
  #|in vec3 aNormal;
  #|uniform mat4 uMvp;
  #|out vec3 vColor;
  #|void main() {
  #|  float light = 0.72 + 0.20 * aNormal.y + 0.08 * aNormal.x;
  #|  vColor = aColor * light;
  #|  gl_Position = uMvp * vec4(aPosition, 1.0);
  #|}

///|
pub let solid_fragment_shader : String =
  #|#version 300 es
  #|precision highp float;
  #|in vec3 vColor;
  #|out vec4 outColor;
  #|void main() {
  #|  outColor = vec4(vColor, 1.0);
  #|}
