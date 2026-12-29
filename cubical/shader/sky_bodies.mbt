///|
let sky_bodies_source : String =
  #| fn skyBodies(ray: vec3f, sun: vec3f, sky: vec3f) -> vec3f {
  #|   let alignment = dot(ray, sun);
  #|   let facing = abs(alignment);
  #|   // The underwater sky passes a zero sun vector, also outside both halos.
  #|   let halo = smoothstep(0.95, 1.0, facing);
  #|   if (halo == 0.0 || ray.y <= 0.0) { return sky; }
  #|   let solar = alignment > 0.0;
  #|   let visibility = smoothstep(0.0, 0.04, ray.y);
  #|   let highSun = smoothstep(0.0, 0.35, sun.y);
  #|   let gold = mix(vec3f(1, 0.53, 0.22), vec3f(1, 0.86, 0.48), highSun);
  #|   let silver = vec3f(0.68, 0.79, 0.96);
  #|   // The orbit lies in XY, so the Z axis stays tangent even at the zenith.
  #|   let tangent = vec2f(-sun.y, sun.x);
  #|   let plane = vec2f(ray.z, dot(ray.xy, tangent)) / facing;
  #|   const radius = 8.0;
  #|   let cell = floor(plane * (radius / 0.092)) + vec2f(0.5);
  #|   let r = length(cell);
  #|   if (r > radius) {
  #|     return mix(sky, select(silver, gold, solar), visibility * 0.2 * halo * halo);
  #|   }
  #|   let rim = r > radius - 1.0;
  #|   if (solar) {
  #|     let core = mix(vec3f(1, 0.85, 0.54), vec3f(1, 1, 0.91), highSun);
  #|     return mix(sky, select(core, gold, rim), visibility);
  #|   }
  #|   let crater = distance(cell, vec2f(-3, 2)) < 2.3 ||
  #|                distance(cell, vec2f(2.5, -3.5)) < 1.6 ||
  #|                distance(cell, vec2f(4, 1)) < 1.0;
  #|   let stone = select(vec3f(0.89, 0.94, 1), silver, crater || rim);
  #|   return mix(sky, stone, visibility);
  #| }
