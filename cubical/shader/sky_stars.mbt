///|
let sky_stars_source : String =
  #| fn skyStars(ray: vec3f) -> f32 {
  #|   // Stereographic coordinates keep stars round without a seam at the zenith.
  #|   let grid = 44.0;
  #|   let p = ray.xz * (grid / (1.0 + abs(ray.y)));
  #|   let origin = floor(p);
  #|   let cell = vec2u(origin + grid);
  #|   let seed = cell.x + 128u * cell.y + select(0u, 16384u, ray.y < 0.0);
  #|   let state = seed * 747796405u + 2891336453u;
  #|   let word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
  #|   let random = unpack4x8unorm((word >> 22u) ^ word);
  #|   let center = origin + 0.2 + 0.6 * random.xy;
  #|   let uv = center / grid;
  #|   // Evaluate the band and the projection's area correction at the star center,
  #|   // so the density threshold can only remove whole stars.
  #|   let scale = 2.0 / (1.0 + dot(uv, uv));
  #|   let height = select(scale - 1.0, 1.0 - scale, ray.y < 0.0);
  #|   let direction = vec3f(uv.x * scale, height, uv.y * scale);
  #|   let latitude = abs(dot(direction, vec3f(2, 3, -6) / 7.0));
  #|   let band = 1.0 - smoothstep(0.0, 0.30, latitude);
  #|   let density = (0.04 + 0.12 * band) * scale * scale;
  #|   let intensity = random.w * random.w;
  #|   let radius = mix(0.00085, 0.00165, intensity);
  #|   let feather = min(0.0028, 0.7 * max(length(dpdx(ray)), length(dpdy(ray))));
  #|   let d = distance(p, center) * (scale / grid);
  #|   let coverage = 1.0 - smoothstep(radius - feather, radius + feather, d);
  #|   return select(0.0, (0.27 + 0.73 * intensity) * coverage, random.z < density);
  #| }
