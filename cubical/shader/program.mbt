///|
let block_vertex_source : String = {
  let scales = Array::makei(16, level => {
    @util.light_level_scale(level).to_double().to_string()
  })
  let table = "\nconst lightScale = array<f32, 16>(\{scales.join(", ")});\n"
  block_surface_source + table + world_vertex_source
}

///|
/// Canonical WGSL modules, shared by the browser and standalone example.
#export_name("getShaderSource")
pub fn shader_source(name : String) -> String {
  let body = match name {
    "world" => block_vertex_source + world_source
    "leaf" => block_vertex_source + leaf_source
    "water" => block_vertex_source + water_source
    "crack" => block_surface_source + crack_source
    "sky" => sky_stars_source + sky_bodies_source + sky_source
    "outline" => outline_source
    "particle" => particle_source
    "solid" => solid_source
    "solid-shadow" => solid_shadow_source
    "item" => item_source
    "gltf" => gltf_source
    _ => abort("unknown shader: \{name}")
  }
  common_source + body
}
