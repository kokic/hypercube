///|
let particle_source : String =
  #| struct VertexOut {
  #|   @builtin(position) position: vec4f,
  #|   @location(0) color: vec3f, @location(1) fogDistance: f32,
  #|   @location(2) uv: vec2f, @location(3) @interpolate(flat) phaseOrOpacity: f32,
  #|   @location(4) @interpolate(flat) snow: u32,
  #| };
  #| @vertex fn vs(@builtin(vertex_index) index: u32, @location(0) particle: vec4f,
  #|               @location(1) color: vec3f, @location(2) phaseOrOpacity: f32) -> VertexOut {
  #|   let corners = array<vec2f, 6>(
  #|     vec2f(-0.5, -0.5), vec2f(-0.5, 0.5), vec2f(0.5, -0.5),
  #|     vec2f(0.5, -0.5), vec2f(-0.5, 0.5), vec2f(0.5, 0.5));
  #|   var corner = corners[index];
  #|   var out: VertexOut;
  #|   out.uv = corner + 0.5;
  #|   out.phaseOrOpacity = phaseOrOpacity;
  #|   out.color = color;
  #|   let weather = u.material.x > 0.0;
  #|   let snow = weather && particle.w < 0.0;
  #|   out.snow = u32(snow);
  #|   if (snow) {
  #|     let angle = color.r;
  #|     corner = cos(angle) * corner + sin(angle) * vec2f(-corner.y, corner.x);
  #|   } else if (!weather && phaseOrOpacity >= 0.0) {
  #|     let phase = phaseOrOpacity;
  #|     // Fold about the diagonal vein. Mirror UVs, not winding, on the back face.
  #|     let facing = cos(phase);
  #|     let vein = vec2f((corner.x + corner.y) * 0.5);
  #|     corner = mix(vein, corner, max(0.24, abs(facing)));
  #|     let tilt = 0.7854 + 0.55 * sin(phase);
  #|     corner = cos(tilt) * corner + sin(tilt) * vec2f(-corner.y, corner.x);
  #|     out.uv = select(out.uv, out.uv.yx, facing < 0.0);
  #|     out.color *= 0.93 + 0.07 * facing;
  #|   }
  #|   // Row multiplication applies the inverse view rotation to the billboard offset.
  #|   var offset = (vec4f(corner * abs(particle.w), 0, 0) * u.view).xyz;
  #|   if (weather) {
  #|     if (snow) {
  #|       out.color = vec3f(0.89, 0.96, 1.0);
  #|     } else if (phaseOrOpacity < 0.0) {
  #|       offset = vec3f(corner.x, 0, -corner.y) * particle.w;
  #|     } else {
  #|       // Rotate only about world Y so looking up never lifts the clipped endpoint.
  #|       let eye = u.camera.xz - particle.xz;
  #|       let right = vec3f(eye.y, 0, -eye.x) / max(length(eye), 0.001);
  #|       offset = right * (corner.x * 0.018) + vec3f(0, out.uv.y * particle.w, 0);
  #|     }
  #|     out.color *= u.sun.w;
  #|   }
  #|   let position = particle.xyz + offset;
  #|   out.position = clipPosition(u.mvp * vec4f(position, 1));
  #|   out.fogDistance = distance(position, u.camera.xyz);
  #|   return out;
  #| }
  #| fn snowCoverage(uv: vec2f, pixel: f32) -> f32 {
  #|   // Reflect all six arms onto one half-branch in the first 30 degrees.
  #|   let p = abs(uv - 0.5);
  #|   let normal = vec2f(-0.5, 0.8660254);
  #|   let arm = abs(p - 2.0 * max(dot(p, normal), 0.0) * normal);
  #|   let stem = max(arm.y - 0.04, arm.x - 0.47);
  #|   let fork = max(abs(arm.x - arm.y - 0.21) - 0.045, arm.x + arm.y - 0.49);
  #|   let feather = 0.55 * pixel;
  #|   let crystal = 1.0 - smoothstep(-feather, feather, min(stem, fork));
  #|   // Blend to a soft core before the rotating branches become subpixel.
  #|   let core = 1.0 - smoothstep(0.08, 0.49, length(p));
  #|   return mix(crystal, core, smoothstep(0.07, 0.18, pixel));
  #| }
  #| @fragment fn fs(v: VertexOut) -> @location(0) vec4f {
  #|   var color = v.color;
  #|   var alpha = 1.0;
  #|   if (u.material.x > 0.0) {
  #|     let pixel = length(dpdx(v.uv));
  #|     let nearFade = smoothstep(0.25, 1.25, v.fogDistance);
  #|     if (v.snow != 0u) {
  #|       alpha = v.phaseOrOpacity * snowCoverage(v.uv, pixel) * nearFade;
  #|     } else if (v.phaseOrOpacity < 0.0) {
  #|       let edge = abs(length(v.uv - 0.5) - 0.41);
  #|       alpha = -v.phaseOrOpacity * (1.0 - smoothstep(0.015, 0.09, edge));
  #|     } else {
  #|       alpha = v.phaseOrOpacity * (1.0 - 0.85 * v.uv.y) * nearFade;
  #|     }
  #|   } else if (v.phaseOrOpacity == -2.0) {
  #|     let p = floor(v.uv * 8.0) - 3.5;
  #|     let r2 = dot(p, p);
  #|     if (r2 > 16.0) { discard; }
  #|     color *= 1.0 - 0.025 * r2;
  #|     if (p.x < 0.0 && p.y > 0.0 && r2 < 6.0) { color = vec3f(1.0, 0.96, 0.63); }
  #|   } else if (v.phaseOrOpacity >= 0.0) {
  #|     // One byte per row, from stem to tip, least significant bit on the left.
  #|     let rows = array<u32, 8>(0x03u, 0x1eu, 0x3eu, 0x7eu, 0xfeu, 0x7cu, 0xf8u, 0xc0u);
  #|     let cell = min(vec2u(v.uv * 8.0), vec2u(7u));
  #|     if ((rows[cell.y] & (1u << cell.x)) == 0u) { discard; }
  #|     if (cell.x == cell.y && cell.y < 6u) { color *= 1.15; }
  #|   }
  #|   let fog = smoothstep(u.params.x, u.params.y, v.fogDistance);
  #|   return vec4f(mix(color, u.fog.rgb, fog), alpha);
  #| }
