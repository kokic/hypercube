///|
/// Canonical WGSL modules, shared by the browser and standalone example.
#export_name("getShaderSource")
pub fn shader_source(name : String) -> String {
  let body = match name {
    "world" => world_vertex_source + world_source
    "leaf" => world_vertex_source + leaf_source
    "water" => world_vertex_source + water_source
    "sky" => sky_source
    "outline" => outline_source
    "solid" => solid_source
    "solid-shadow" => solid_shadow_source
    "item" => item_source
    "gltf" => gltf_source
    _ => abort("unknown shader: \{name}")
  }
  common_source + body
}
