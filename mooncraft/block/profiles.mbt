///|
fn full_cube_boxes(_state : UInt32) -> Array[@shape.Box] {
  [@shape.Box::{ min: [0.0F, 0.0F, 0.0F], max: [1.0F, 1.0F, 1.0F], }]
}

///|
fn no_boxes(_state : UInt32) -> Array[@shape.Box] {
  []
}

///|
fn torch_boxes(state : UInt32) -> Array[@shape.Box] {
  [@genus.Torch::shape_box_by_state(state)]
}

///|
fn grass_path_boxes(_state : UInt32) -> Array[@shape.Box] {
  [
    @shape.Box::{
      min: [0.0F, 0.0F, 0.0F],
      max: [1.0F, @genus.GRASS_PATH_MAX_Y, 1.0F],
    },
  ]
}

///|
fn liquid_boxes(_state : UInt32) -> Array[@shape.Box] {
  [
    @shape.Box::{
      min: [0.0F, 0.0F, 0.0F],
      max: [1.0F, @genus.LIQUID_MAX_Y, 1.0F],
    },
  ]
}

///|
fn cactus_boxes(_state : UInt32) -> Array[@shape.Box] {
  [
    @shape.Box::{
      min: [@genus.CACTUS_MIN, 0.0F, @genus.CACTUS_MIN],
      max: [@genus.CACTUS_MAX, 1.0F, @genus.CACTUS_MAX],
    },
  ]
}

///|
fn slab_boxes(state : UInt32) -> Array[@shape.Box] {
  [@genus.Slab::box(state)]
}

///|
fn vertical_slab_boxes(state : UInt32) -> Array[@shape.Box] {
  [@genus.VerticalSlab::box(state)]
}

///|
let air_profile : BlockProfile = {
  model: @genus.default_model,
  collision_boxes: no_boxes,
  raycast_boxes: no_boxes,
  outline_boxes: no_boxes,
  selectable: false,
  raycast_mode: RaycastMode::Skip,
}

///|
let cube_profile : BlockProfile = {
  model: @genus.default_model,
  collision_boxes: full_cube_boxes,
  raycast_boxes: full_cube_boxes,
  outline_boxes: full_cube_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let grass_path_profile : BlockProfile = {
  model: @genus.grass_path_model,
  collision_boxes: grass_path_boxes,
  raycast_boxes: grass_path_boxes,
  outline_boxes: grass_path_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let liquid_profile : BlockProfile = {
  model: @genus.liquid_model,
  collision_boxes: no_boxes,
  raycast_boxes: liquid_boxes,
  outline_boxes: liquid_boxes,
  selectable: false,
  raycast_mode: RaycastMode::LiquidBounds,
}

///|
let cactus_profile : BlockProfile = {
  model: @genus.cactus_model,
  collision_boxes: cactus_boxes,
  raycast_boxes: cactus_boxes,
  outline_boxes: cactus_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let plant_profile : BlockProfile = {
  model: @genus.plant_model,
  collision_boxes: no_boxes,
  raycast_boxes: @genus.plant_boxes,
  outline_boxes: @genus.plant_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let slab_profile : BlockProfile = {
  model: @genus.slab_model,
  collision_boxes: slab_boxes,
  raycast_boxes: slab_boxes,
  outline_boxes: slab_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let vertical_slab_profile : BlockProfile = {
  model: @genus.vertical_slab_model,
  collision_boxes: vertical_slab_boxes,
  raycast_boxes: vertical_slab_boxes,
  outline_boxes: vertical_slab_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let stairs_profile : BlockProfile = {
  model: @genus.stairs_model,
  collision_boxes: @genus.stairs_boxes,
  raycast_boxes: @genus.stairs_boxes,
  outline_boxes: @genus.stairs_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let fence_profile : BlockProfile = {
  model: @genus.fence_model,
  collision_boxes: @genus.fence_boxes,
  raycast_boxes: @genus.fence_boxes,
  outline_boxes: @genus.fence_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let pane_profile : BlockProfile = {
  model: @genus.pane_model,
  collision_boxes: @genus.pane_boxes,
  raycast_boxes: @genus.pane_boxes,
  outline_boxes: @genus.pane_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let fence_gate_profile : BlockProfile = {
  model: @genus.fence_gate_model,
  collision_boxes: @genus.fence_gate_boxes,
  raycast_boxes: @genus.fence_gate_boxes,
  outline_boxes: @genus.fence_gate_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let trapdoor_profile : BlockProfile = {
  model: @genus.trapdoor_model,
  collision_boxes: @genus.trapdoor_boxes,
  raycast_boxes: @genus.trapdoor_boxes,
  outline_boxes: @genus.trapdoor_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let door_profile : BlockProfile = {
  model: @genus.door_model,
  collision_boxes: @genus.door_boxes,
  raycast_boxes: @genus.door_boxes,
  outline_boxes: @genus.door_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let ladder_profile : BlockProfile = {
  model: @genus.ladder_model,
  collision_boxes: @genus.ladder_boxes,
  raycast_boxes: @genus.ladder_boxes,
  outline_boxes: @genus.ladder_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let camp_cot_profile : BlockProfile = {
  model: @genus.camp_cot_model,
  collision_boxes: @genus.camp_cot_boxes,
  raycast_boxes: @genus.camp_cot_boxes,
  outline_boxes: @genus.camp_cot_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
let waymark_profiles : Map[@genus.Waymark, BlockProfile] = {
  let profiles = Map([])
  for kind in @genus.waymarks {
    profiles[kind] = BlockProfile::{
      model: kind.model(),
      collision_boxes: @genus.waymark_boxes,
      raycast_boxes: @genus.waymark_boxes,
      outline_boxes: @genus.waymark_boxes,
      selectable: true,
      raycast_mode: Bounds,
    }
  }
  profiles
}

///|
let lantern_profile : BlockProfile = {
  model: @genus.lantern_model,
  collision_boxes: @genus.lantern_boxes,
  raycast_boxes: @genus.lantern_boxes,
  outline_boxes: @genus.lantern_boxes,
  selectable: true,
  raycast_mode: RaycastMode::Bounds,
}

///|
fn torch_profile(model : @shape.Model) -> BlockProfile {
  {
    model,
    collision_boxes: torch_boxes,
    raycast_boxes: torch_boxes,
    outline_boxes: torch_boxes,
    selectable: true,
    raycast_mode: RaycastMode::Bounds,
  }
}

///|
/// Boxes derived from the baked glTF model's per-primitive bounds so collision,
/// raycast, and outline match the actual geometry. Falls back to a full cube
/// while the model is still loading.
fn gltf_model_boxes(name : String, state : UInt32) -> Array[@shape.Box] {
  match @gltf.block_gltf_model(name) {
    None => full_cube_boxes(state)
    Some(model) =>
      model.primitives.map(primitive => @shape.Box::{
        min: [primitive.min_x, primitive.min_y, primitive.min_z],
        max: [primitive.max_x, primitive.max_y, primitive.max_z],
      })
  }
}

///|
/// Block whose render geometry is a baked glTF model. Collision and raycast
/// boxes follow the model's own extents; only the render model differs from
/// the procedural shapes.
fn gltf_profile(name : String) -> BlockProfile {
  let boxes = state => gltf_model_boxes(name, state)
  {
    model: @genus.default_model,
    collision_boxes: boxes,
    raycast_boxes: boxes,
    outline_boxes: boxes,
    selectable: true,
    raycast_mode: RaycastMode::Bounds,
  }
}

///|
fn facing_profile(block : Block) -> BlockProfile {
  match block.facing {
    Facing::Axis => { ..cube_profile, model: @genus.log_model, }
    Facing::Horizontal =>
      { ..cube_profile, model: @genus.horizontal_facing_model, }
    Facing::Six => { ..cube_profile, model: @genus.six_facing_model, }
    Facing::None => cube_profile
  }
}

///|
fn profile_by_block(block : Block) -> BlockProfile {
  match block.shape {
    Shape::Air => air_profile
    Shape::GrassPath => grass_path_profile
    Shape::Slab => slab_profile
    Shape::VerticalSlab => vertical_slab_profile
    Shape::Stairs(_) => stairs_profile
    Shape::Fence => fence_profile
    Shape::Pane => pane_profile
    Shape::FenceGate(_) => fence_gate_profile
    Shape::Trapdoor(_) => trapdoor_profile
    Shape::Door(_) => door_profile
    Shape::Ladder(_) => ladder_profile
    Shape::CampCot => camp_cot_profile
    Shape::Waymark(kind) => waymark_profiles[kind]
    Shape::Lantern => lantern_profile
    Shape::Liquid => liquid_profile
    Shape::Cactus => cactus_profile
    Shape::Plant(BerryShoot) =>
      {
        ..plant_profile,
        raycast_boxes: @genus.shoot_boxes,
        outline_boxes: @genus.shoot_boxes,
      }
    Shape::Plant(WheatShoot | WheatSprout | WheatHead | RipeWheat) =>
      {
        ..plant_profile,
        model: @genus.wheat_model,
        raycast_boxes: @genus.wheat_boxes,
        outline_boxes: @genus.wheat_boxes,
      }
    Shape::Plant(_) => plant_profile
    Shape::Torch => torch_profile(@genus.torch_model)
    Shape::RedstoneTorch => torch_profile(@genus.redstone_torch_model)
    Shape::RedstoneTorchClassic =>
      torch_profile(@genus.redstone_torch_classic_model)
    Shape::Cube => facing_profile(block)
    Shape::Gltf => gltf_profile(block.name)
  }
}
