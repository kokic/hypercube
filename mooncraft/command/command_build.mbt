///|
pub enum BuildType {
  Oak
  FallenOak
  Cactus
  NetherSpire
}

///|
let build_types : Map[String, BuildType] = {
  "oak": Oak,
  "fallen_oak": FallenOak,
  "cactus": Cactus,
  "nether_spire": NetherSpire,
}

///|
pub fn BuildType::from_name(name : String) -> BuildType? {
  build_types.get(name)
}

///|
fn build_deltas(
  seed : UInt32,
  build_type : BuildType,
  wx : Int32,
  wy : Int32,
  wz : Int32,
) -> Array[@level.BlockDelta] {
  let deltas : Array[@level.BlockDelta] = []
  let set_block = (x : Int32, y : Int32, z : Int32, id : UInt32) => {
    deltas.push(
      @level.BlockDelta::new(
        x,
        y,
        z,
        @block.lookup_by_internal_id(id).map_or(@schema.AIR_NAME, b => b.name),
      ),
    )
  }
  match build_type {
    Oak => @feature.place_oak_tree_genus(set_block, wx, wy, wz, seed~)
    FallenOak => @feature.place_fallen_oak_tree(set_block, wx, wy, wz, seed~)
    Cactus => @feature.place_cactus(set_block, wx, wy, wz, seed~)
    NetherSpire => @structure.place_nether_spire(set_block, wx, wy, wz)
  }
  deltas
}
