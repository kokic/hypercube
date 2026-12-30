///|
let texture_index : @hashmap.HashMap[String, Int32] = {
  let names = collect_texture_names()
  let idx : @hashmap.HashMap[String, Int32] = @hashmap.HashMap([])
  for i in 0..<names.length() {
    idx[names[i]] = i
  }
  idx
}

///|
let block_registry : BlockRegistry[Block] = {
  let block_by_name = @hashmap.HashMap([])
  let block_by_id = @hashmap.HashMap([])
  for def in blocks {
    block_by_name[def.name] = def
    block_by_id[def.internal_id()] = def
  }
  BlockRegistry::from_maps(block_by_name, block_by_id)
}

///|
pub let render_registry : BlockRegistry[RenderBlock] = {
  let render_by_name = @hashmap.HashMap([])
  let render_by_id = @hashmap.HashMap([])
  for def in render_definitions() {
    let resolve_layer = (tex_name : String?) => {
      tex_name.bind(name => texture_index.get(name)).unwrap_or(0)
    }
    let faces = @shape.FaceLayerIndices::{
      pos_x: resolve_layer(def.faces.pos_x),
      neg_x: resolve_layer(def.faces.neg_x),
      pos_y: resolve_layer(def.faces.pos_y),
      neg_y: resolve_layer(def.faces.neg_y),
      pos_z: resolve_layer(def.faces.pos_z),
      neg_z: resolve_layer(def.faces.neg_z),
    }
    let neighbor_faces = if def.is_farmland() {
      let dry = { ..faces, pos_y: texture_index[DRY_FARMLAND_TOP] }
      Some(neighbor => if has_irrigation(neighbor) { faces } else { dry })
    } else {
      None
    }
    let rb = RenderBlock::{
      block: def.engine_block(),
      faces,
      neighbor_faces,
      internal_id: def.internal_id(),
    }
    render_by_id[rb.internal_id] = rb
  }
  for def in blocks {
    render_by_name[def.name] = render_by_id[def.internal_id()]
  }
  BlockRegistry::from_maps(render_by_name, render_by_id)
}

///|
pub fn lookup_by_name(name : String) -> Block? {
  block_registry.get_by_name(name)
}

///|
pub fn lookup_by_internal_id(internal_id : @schema.InternalID) -> Block? {
  block_registry.get_by_internal_id(internal_id)
}

///|
pub fn name_to_internal_id(name : String) -> @schema.InternalID {
  block_registry
  .get_by_name(name)
  .map(block => block.internal_id())
  .unwrap_or(@schema.AIR_ID)
}
